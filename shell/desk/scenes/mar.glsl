float s_fish(vec2 q,float h){
  float r=(.25+h*h)/(2.*h);
  float d=length(vec2(q.x,abs(q.y)+r-h))-r;
  float y=abs(q.y);
  float tail=max((y-(-q.x-.34)*.62)*.85,(-q.x-.58-y*.55)*.87);
  float fin=max(length(vec2(q.x+.06,y-h*.55))-.23,-q.x-.24-y*.25);
  return min(min(d,tail),fin);
}

vec3 s_m(vec3 l,vec3 d){return mix(l,d,M);}
vec3 s_li(){return s_m(C[0],sol());}
float s_edge(float x){return smoothstep(.12,.95,abs(x)/(.5*R.x/R.y));}
float s_kelp(vec2 p,float w,float hm,float len,float k,float g){
  float y=p.y+.52,d=1.,c0=floor(p.x/w);
  for(int j=-1;j<=1;j++){
    float c=c0+float(j),a=h1(c+k),b=h1(c*1.7+k+31.);
    float cx=(c+.5+(a-.5)*.5)*w;
    float e=s_edge(cx);
    if(b>.35+.6*e) continue;
    float h=max(hm*(.3+.7*e)*(.65+.5*a)*g-.01,.001);
    float t=sat(y/h);
    float u=p.x-cx-w*.42*t*sin(y*7.+a*6.28+L*.45);
    float s=u<0.?0.:.5,au=abs(u);
    float l=len*smoothstep(0.,.45,1.-t)*(.6+.4*smoothstep(0.,.2,t))+.0002;
    float sp=len*.8;
    float f=(fract((y-au*1.1)/sp+s+a)-.5)*sp;
    float q=min(au/l,3.);
    float leaf=(abs(f)-len*.95*q*(1.-q))*.55;
    float stem=au-len*.09*(1.-t*.8);
    d=min(d,max(min(leaf,stem),y-h));
  }
  return d;
}
vec3 s_water(vec2 p,vec2 sp){
  float t=p.y+.5;
  vec3 c=mix(mix(C[0],C[1],.6),mix(C[1],C[2],.8),smoothstep(0.,.55,t));
  c=mix(c,mix(C[2],C[3],.75),smoothstep(.4,1.1,t));
  float g=exp(-length((p-sp)*vec2(.8,1.))*2.7);
  c=mix(c,mix(C[3],sol(),.6),g*.8);
  
  vec3 k=mix(mix(C[2],C[3],.38),mix(C[1],C[2],.7),smoothstep(0.,.55,t));
  k=mix(k,mix(C[0],C[1],.6),smoothstep(.4,1.1,t));
  k=mix(k,C[0],g*.85);
  return s_m(k,c);
}
float s_near(float x){return -.415+.07*n1(x*2.3+40.)+.05*s_edge(x);}
vec3 s_school(vec3 col,vec2 p,vec2 c,vec2 ext,float sz,float dir,float sp,float e,vec3 top,vec3 bot,float k){
  float W=.5*R.x/R.y+.15;
  for(int i=0;i<13;i++){
    float f=float(i),a=h1(f+k),an=f*2.4+k;
    float r=sqrt((f+.5)/13.);
    vec2 o=c+vec2(cos(an),sin(an))*r*ext;
    o.x=mod(o.x+dir*sp*L+W,2.*W)-W-dir*(1.-e)*2.*W;
    o.y+=.008*sin(L*.4+a*6.28);
    float s=sz*(.75+.5*a);
    vec2 q=(p-o)/s; q.x*=dir;
    if(dot(q,q)>1.2) continue;
    q.y+=sin(q.x*4.+L*2.2+a*6.28)*.07*(.5-q.x);
    float d=s_fish(q,.17)*s;
    col=mix(col,mix(bot,top,smoothstep(-.1,.12,q.y)),aa(d));
  }
  return col;
}
vec3 s_hero(vec3 col,vec2 p,vec2 c,float s,float dir,float ph){
  vec2 q=(p-c)/s; q.x*=dir;
  q=rot(.06*sin(L*.31+ph))*q;
  if(dot(q,q)>1.4) return col;
  q.y+=sin(q.x*3.5+L*1.6+ph)*.05*(.5-q.x);
  float h=.27,r=(.25+h*h)/(2.*h);
  float d=s_fish(q,h)*s;
  float body=(length(vec2(q.x,abs(q.y)+r-h))-r)*s;
  vec3 li=s_li();
  vec3 fin=s_m(mix(C[4],C[5],.3),mix(C[4],C[1],.35));
  fin=mix(fin,C[4],smoothstep(.1,.4,abs(q.y)));
  col=mix(col,fin,aa(d));
  vec3 b=mix(s_m(mix(C[4],C[5],.25),mix(C[4],C[1],.4)),C[4],smoothstep(-.24,.02,q.y));
  b=mix(b,li,mix(.3,.45,M)*smoothstep(.02,.27,q.y));
  float bend=q.x+q.y*q.y*1.6;
  float s1=abs(bend-.19)-.045,s2=abs(bend+.1)-.05,st=min(s1,s2);
  b=mix(b,s_m(mix(C[5],C[4],.15),mix(C[0],C[1],.3)),aa((st-.018)*s));
  b=mix(b,mix(li,C[3],.35*smoothstep(.1,-.25,q.y)),aa(st*s));
  vec2 f=rot(-.45-.18*sin(L*1.1+ph))*(q-vec2(.0,-.05));
  float pf=(length(vec2(f.x+.04,abs(f.y)+.08))-.13)*s;
  b=mix(b,mix(C[4],li,.3),aa(pf));
  vec2 ey=q-vec2(.335,.045);
  b=mix(b,li,aa((length(ey)-.04)*s));
  b=mix(b,s_m(C[5],C[0]),aa((length(ey-vec2(.006,0.))-.027)*s));
  b=mix(b,li,aa((length(ey-vec2(.012,.012))-.009)*s));
  return mix(col,b,aa(body));
}
vec3 scene(vec2 p){
  float A=R.x/R.y,sd=h1(3.)<.5?-1.:1.,zs=mix(.82,1.22,Z);
  vec2 sp=vec2(sd*A*.17,.6);
  vec3 li=s_li(),wat=s_water(p,sp),col=wat;
  vec3 glow=mix(C[0],C[1],.4);
  
  float gl=n2(vec2(p.x*5.+L*.05,p.y*34.-L*.12));
  col=mix(col,s_m(C[0],mix(C[3],li,.55)),smoothstep(.6,.68,gl)*smoothstep(.36,.52,p.y)*mix(.7,.45,M));
  
  float an=atan(p.x-sp.x,sp.y+.12-p.y);
  float ra=smoothstep(.35,.85,n1(an*9.+20.+L*.06))*.65+smoothstep(.45,.9,n1(an*21.+60.-L*.09))*.4;
  float re=io((T-.6)/1.8);
  float ray=ra*smoothstep(-.5,.45,p.y+.25*(1.-re))*exp(-abs(an)*.8)*re;
  col=mix(col,s_m(C[0],mix(C[3],li,.5)),ray*mix(.65,.42,M));
  
  float e1=eo((T-.4)/1.5),e2=eo((T-.7)/1.5),e3=eo((T-1.)/1.5);
  float ed=s_edge(p.x);
  float y1=-.27+.2*n1(p.x*3.1+10.)*(.45+.8*ed)+.03*n1(p.x*11.+5.)+.08*ed-(1.-e1)*.6;
  vec3 c1=mix(s_m(mix(C[2],C[3],.5),mix(C[1],C[2],.6)),wat,.55);
  c1=mix(c1,s_m(glow,mix(C[2],C[3],.6)),.35*exp(-max(y1-p.y,0.)*14.));
  col=mix(col,c1,aa((p.y-y1)*.75));
  
  float f1=eo((T-2.)/2.2),f2=eo((T-2.2)/2.1);
  vec3 dk=mix(wat,s_m(C[3],C[1]),mix(.5,.6,M));
  col=s_school(col,p,vec2(sd*A*.3,.17),vec2(.17,.065),.032*zs,-sd,.008,f1,mix(dk,s_m(C[3],C[2]),.3),dk,50.);
  
  float g1=eo((T-1.3)/2.),g2=eo((T-1.6)/2.1),g3=eo((T-1.9)/2.2);
  float k1=s_kelp(p,.085*zs,.6,.03*zs,100.,g1);
  col=mix(col,mix(s_m(mix(C[2],C[3],.65),mix(C[1],C[2],.55)),wat,.35),aa(k1));
  
  float y2=-.37+.13*n1(p.x*2.2+70.)+.1*ed-(1.-e2)*.6;
  vec3 c2=mix(s_m(mix(C[2],C[3],.6),C[1]),s_m(mix(C[3],C[5],.12),mix(C[0],C[1],.6)),smoothstep(0.,.2,y2-p.y));
  c2=mix(c2,s_m(glow,mix(C[2],C[3],.5)),.5*exp(-max(y2-p.y,0.)*22.)*exp(-abs(p.x-sp.x)*1.2));
  vec2 cq=vec2(p.x*13.,(p.y-y2)*42.);
  float ca=abs(n2(cq+vec2(L*.12,3.))-n2(cq*1.1+vec2(17.,L*.1)));
  c2=mix(c2,s_m(glow,mix(C[2],C[3],.6)),.3*(1.-smoothstep(.02,.12,ca))*exp(-abs(p.x-sp.x)*2.)*re);
  col=mix(col,c2,aa((p.y-y2)*.9));
  
  vec3 ft=s_m(mix(C[3],C[5],.22),mix(C[3],li,.65)),fb=s_m(mix(C[2],C[3],.55),mix(C[2],C[3],.7));
  col=s_school(col,p,vec2(-sd*A*.2,.03),vec2(.2,.09),.056*zs,sd,.013,f2,ft,fb,7.);
  
  float k2=s_kelp(p,.13*zs,.74,.046*zs,200.,g2);
  vec3 kc=mix(s_m(mix(C[3],C[5],.38),mix(C[0],C[1],.75)),s_m(mix(C[2],C[3],.88),mix(C[1],C[2],.75)),smoothstep(-.4,.2,p.y));
  col=mix(col,kc,aa(k2));
  
  float h=eo((T-2.3)/1.9),W=A+.4;
  vec2 hc=vec2(sp.x-sd*.02,-.035+.03*(h1(8.)-.5));
  hc+=vec2(.035*sin(L*.17),.014*sin(L*.29));
  vec2 hb=vec2(sp.x+sd*.2,-.15)+vec2(.03*sin(L*.21),.012*sin(L*.37));
  float hh=eo((T-2.6)/1.7);
  col=s_hero(col,p,hb+vec2(sd*(1.-hh)*W,0.),.105*zs,-sd,2.);
  col=s_hero(col,p,hc+vec2(sd*(1.-h)*W,0.),.2*zs,-sd,0.);
  
  float w=.034*zs,ci=floor(p.x/w),cx=(ci+.5)*w;
  float gr=smoothstep(.45,.65,n1(ci*.23+300.));
  float th=max((.03+.1*h1(ci+400.))*gr*back((T-2.)/1.5),w*.4);
  float by=s_near(cx)-(1.-e3)*.6-(1.-gr)*.09;
  vec2 tq=vec2(p.x-cx,p.y-by);
  vec3 tc=mix(s_m(mix(C[4],C[5],.5),mix(C[0],C[1],.6)),s_m(mix(C[4],C[5],.1),mix(C[4],C[1],.35)),smoothstep(-.02,.11,tq.y));
  tc=mix(tc,s_m(mix(C[4],C[0],.5),C[4]),.35*smoothstep(-.1,.4,tq.x*sd/w));
  col=mix(col,tc,aa(box(tq,vec2(w*.4,th),w*.36)));
  col=mix(col,s_m(mix(C[4],C[5],.65),mix(C[0],C[1],.4)),aa(length(vec2(tq.x,(tq.y-th+w*.27)*1.9))-w*.24));
  
  float y3=s_near(p.x)-(1.-e3)*.6;
  vec3 c3=mix(s_m(mix(C[3],C[5],.35),mix(C[0],C[1],.65)),s_m(mix(C[3],C[5],.6),C[0]),smoothstep(0.,.13,y3-p.y));
  c3=mix(c3,C[2],.4*exp(-max(y3-p.y,0.)*60.)*exp(-abs(p.x-sp.x)));
  col=mix(col,c3,aa(p.y-y3));
  
  for(int i=0;i<3;i++){
    float f=float(i),cw=(.034+.02*f)*zs,c=floor(p.x/cw),a=h1(c+f*57.+500.);
    if(a>.24) continue;
    float yy=p.y/cw-L*(.3+.9*a)-a*40.,r0=floor(yy),b=h2(vec2(c+f*19.,r0));
    if(b>.55) continue;
    float en=back((T-2.8-.8*(p.y+.5))/.75);
    float r=(.09+.3*b)*en;
    vec2 q=vec2(fract(p.x/cw)-.5+.16*sin(L*.7+b*40.),fract(yy)-.5);
    float l=length(q),al=smoothstep(.5,.3,p.y)*step(.001,r);
    vec3 bc=mix(C[3],li,.6);
    col=mix(col,s_m(C[0],bc),mix(.35,.2,M)*al*aa((l-r)*cw));
    col=mix(col,s_m(mix(C[1],C[3],.45),bc),.75*al*aa((abs(l-r)-.022)*cw));
    col=mix(col,li,.9*al*aa((length(q-vec2(sd*.35,.4)*r)-r*.2)*cw));
  }
  
  float fe=smoothstep(.5,.8,abs(p.x)/(.5*A));
  float k3=s_kelp(p,.21*zs,.85*fe,.075*zs,300.,g3);
  col=mix(col,s_m(mix(C[3],C[5],.68),mix(C[0],C[1],.22)),aa(k3)*step(.001,fe));
  col=mix(col,s_m(mix(C[2],C[3],.6),C[0]),mix(.14,.3,M)*smoothstep(.55,1.1,length(p/vec2(A,1.))*1.6));
  return mix(C[0],col,io(T/1.5));
}
