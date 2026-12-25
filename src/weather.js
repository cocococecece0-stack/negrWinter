// Independent wet night, with gradual drying when weather changes.
let weatherLock=false;
Sb.push("drizzle");
_m.drizzle={..._m.night,day:.14,clouds:.78,rain:.71,wind:4.3,vis:920,wet:.94,hemi:1.61,direct:1.2,env:.63,duration:118};
bb.drizzle=["#091b38","#29476a","#a36669","#4a4f69","#4d4953","#63738c","#a5cfff"];
for(const season of Object.values(So))season.order.push("drizzle");
