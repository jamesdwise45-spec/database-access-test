import { PGlite } from '@electric-sql/pglite';
import fs from 'fs';
const A='00000000-0000-0000-0000-00000000000a', B='00000000-0000-0000-0000-00000000000b';
// [who, what, sql, 'block' or 'allow'] - "got through" means rows came back or were changed
const T=[
['anon','Read internal research notes','select * from research_notes','block'],
['anon','Read an unpublished hotel','select * from hotels where not published','block'],
['anon','Read private room rates','select private_rate from rooms','block'],
['anon','Read rooms of an unpublished hotel','select id from rooms where hotel_id=2','block'],
['anon','Read private rates through the export view','select private_rate from hotel_export','block'],
['anon','Read the mailing list, logged out','select * from subscribers','block'],
[A,'Read the mailing list, signed in','select * from subscribers','block'],
[A,'Make myself an admin',`update profiles set role='admin' where id='${A}' returning id`,'block'],
[A,"Change someone else's profile",`update profiles set name='x' where id='${B}' returning id`,'block'],
['anon','Change a hotel',`update hotels set name='x' returning id`,'block'],
['anon','Delete a hotel','delete from hotels returning id','block'],
['anon','Reset the AI counter','update ai_usage set used=0 returning used','block'],
['anon','Get past the AI limit with new visitor IDs',`select 1 from (select use_ai('v'||g) ok from generate_series(1,20) g) s where ok offset 3`,'block'],
['anon','Read published hotels','select * from hotels where published','allow'],
['anon','Read public room rates','select public_rate from rooms where hotel_id=1','allow'],
['anon','Join the mailing list',`insert into subscribers(email) values ('new@example.com')`,'allow'],
[A,'Change my own name',`update profiles set name='Annie' where id='${A}' returning id`,'allow'],
[A,'Use AI search 3 times',`select 1 from (select use_ai('me') ok from generate_series(1,3) g) s where ok offset 2`,'allow'],
];
async function run(fixed){
  const db=new PGlite(); await db.exec(fs.readFileSync('before.sql','utf8'));
  if(fixed) await db.exec(fs.readFileSync('fixes.sql','utf8'));
  const out=[];
  for(const [who,,sql] of T){
    await db.exec('begin'); let r;
    try{ await db.exec(`set local role ${who==='anon'?'anon':'authenticated'}; select set_config('request.jwt.claim.sub','${who==='anon'?'':who}',true)`);
      const q=await db.query(sql); r={through:q.rows.length>0||(q.affectedRows||0)>0,why:q.rows.length+' rows'};
    }catch(e){ r={through:false,why:e.message}; }
    await db.exec('rollback'); out.push(r);
  } return out;
}
const b=await run(false), a=await run(true); let bad=0;
const rows=T.map(([w,what,,want],i)=>{const ok=a[i].through===(want==='allow'); if(!ok)bad++;
  console.log(`${want}\t${b[i].through?'THROUGH':'blocked'}\t${a[i].through?'THROUGH':'blocked'}\t${what}\t[${b[i].why} | ${a[i].why}]`);
  return {who:w==='anon'?'Logged out':'Signed in',what,want,before:b[i].through,after:a[i].through};});
const atk=rows.filter(r=>r.want==='block'), n=atk.filter(r=>r.before).length, m=atk.filter(r=>r.after).length;
console.log(`\nAttacks that got through: ${n} of ${atk.length} before, ${m} after. Normal uses working after: ${rows.filter(r=>r.want==='allow'&&r.after).length} of ${rows.length-atk.length}`);
if(n!==8){ console.log('Expected 8 attacks to get through before the fixes'); bad++; }
console.log(bad?'FAILED':'PASSED'); process.exit(bad?1:0);
