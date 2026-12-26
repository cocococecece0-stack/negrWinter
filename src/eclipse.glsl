// Angular coordinates keep the orbit fixed in the sky when the camera moves.
if(veil9>.5 && y>-.12){
  vec3 groundSky10=sky;
  vec3 pole=normalize(veil9<1.5?vec3(.75,.247,.75):vec3(.245,.216,-.97));
  vec3 east9=normalize(cross(pole,vec3(0,1,0))),north9=cross(east9,pole);
  vec2 orbital=vec2(dot(d,east9),dot(d,north9));
  float angular=acos(clamp(dot(d,pole),-1.,1.)), a9=atan(orbital.y,orbital.x+.00001);
  float r9=angular/.127,edge9=max(.002,fwidth(r9));
  vec2 arc=vec2(az*.32,h*.67);
  vec2 swirl=texture2D(nmap,arc*1.55+vec2(.0,clock*.002)).rg-.5;
  float cold=texture2D(nmap,arc*2.27+swirl*.26).r;
  float mist=texture2D(nmap,arc*4.5+swirl*.31).b;
  float veil=.24+.06*sin(az*6.+clock*.12)+swirl.y*.28;
  float threads=texture2D(nmap,vec2(az*6.+h*.57+clock*.003,h*.048)).g;
  float aurora9=exp(-abs(h-veil)*11.)*(.3+.8*threads)*smoothstep(.15,.79,cold);
  vec3 high=mix(vec3(.018,.012,.068),vec3(.165,.04,.22),cold*mist*1.6);
  high+=vec3(.022,.48,.55)*aurora9+vec3(.16,.064,.26)*mist*mist;
  vec2 grid=vec2(az,h)*255.;
  float star=rnd(floor(grid));
  high+=smoothstep(.972,1.,star)*exp(-38.*dot(fract(grid)-.5,fract(grid)-.5))*(1.+.4*sin(clock*1.8+star*500.));
  sky=mix(sky,high,smoothstep(-.065,.28,y)*(.87-.31*daylight));
  sky+=vec3(.45,.055,.027)*exp(-abs(y-.045)*11.)*(.46+.63*cold);
  if(r9<5.){
   vec2 disc=orbital/.127;
   float plume=texture2D(nmap,vec2(a9*.78-clock*.011,r9*.19)).r;
   float crackle=texture2D(nmap,vec2(a9*3.82+clock*.006,r9*.057)).b;
   float outside=max(r9-1.,0.);
   vec3 amber9=mix(vec3(1.,.17,.027),vec3(1.,.69,.32),.5+.5*sin(a9*2.));
   sky+=amber9*(.28*exp(-outside*1.72)+exp(-outside*(9.+24.*plume))*(.6+crackle*2.3));
   float lobe=texture2D(nmap,disc*.58+swirl*.14).r;
   vec3 eclipse=mix(vec3(.012,.004,.034),vec3(.13,.033,.1),lobe*lobe);
   eclipse+=vec3(.07,.14,.30)*pow(max(0.,-disc.y),3.)*.75;
   sky=mix(sky,eclipse,1.-smoothstep(1.-edge9,1.+edge9,r9));
   sky+=amber9*(5.*exp(-abs(r9-1.)/(.019+edge9))+.28*exp(-abs(r9-.98)*13.));
   float track=abs(length(vec2(disc.x*.45,(disc.y-.22*disc.x)*2.))-1.);
   float near9=1.-smoothstep(-.04,.04,disc.y-.22*disc.x);
   sky+=vec3(1.,.51,.22)*exp(-track*48.)*mix(smoothstep(.98,1.01,r9),1.,near9)*.71;
   sky+=vec3(.7,.31,.12)*exp(-abs(r9-1.45)*190.)*(.3+.7*smoothstep(.87,.96,sin(a9*68.+clock*.3)));
   sky=mix(sky,body,mass*.3*smoothstep(.63,1.,cover));
  }

  if(veil9>3.5){
    float ribbon10=exp(-abs(h-veil+.08*sin(az*4.+clock*.17))*13.);
    sky=sky*.24+sky.bgr*.62+vec3(.07,.95,.72)*ribbon10*(.26+threads);
  }else if(veil9>2.5){
    sky=mix(groundSky10,vec3(1.14,.33,.08),.41*exp(-abs(y-.003)*7.));
    sky+=vec3(1.7,.58,.13)*exp(-angular*8.)+vec3(6.,3.,1.)*(1.-smoothstep(.032,.035,angular));
  }
}
