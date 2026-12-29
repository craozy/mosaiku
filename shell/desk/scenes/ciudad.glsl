float s_sg(){return h1(3.)>.5?1.:-1.;}

vec3 s_m(vec3 dia,vec3 noche){return mix(dia,noche,M);}

vec3 s_layer(vec3 col,vec2 p,float w,float base,float amp,float id,vec3 body,vec3 haze,float lit,float t0,float mx){
  float x=p.x/w+id*7.3,i=floor(x),f=(fract(x)-.5)*w;
  float a=h1(i+id*31.),b=h1(i*1.7+id*57.+3.),c=h1(i*2.3+id*11.+9.);
  float cx=(i+.5-id*7.3)*w;
  float g=back((T-t0-a*.7)/1.);
  float env=mix(.55,1.,smoothstep(.04,.5,abs(cx-mx)));
  float H=(base+amp*a)*env*g;
  float hw=w*(.37+.12*b);
  float ls=mx>cx?1.:-1.;
  float d=box(vec2(f,p.y-H*.5+.25),vec2(hw,H*.5+.25),.0015);
  
  float y=p.y-H;
  if(c<.28){
    d=min(d,box(vec2(f,y),vec2(hw*.68,.018*g),.001));
    d=min(d,box(vec2(f,y),vec2(hw*.36,.036*g),.001));
    d=min(d,box(vec2(f,y),vec2(.0011,.075*g),.0005));
  }else if(c<.48){
    d=min(d,box(vec2(f-hw*.4,y),vec2(.0012,.05*g),.0005));
    d=min(d,box(vec2(f+hw*.3,y),vec2(hw*.3,.011*g),.001));
  }else if(c<.68){
    float r=y-(f*ls/hw*.5+.5)*.035*g;
    d=min(d,max(max(r*.85,abs(f)-hw),-y-.01));
  }else if(c<.82){
    d=min(d,length(vec2(f,y/.8))-hw*.62*g);
  }
  vec3 bc=mix(body,haze,.6*exp(-max(p.y,0.)*9.));
  
  bc=mix(bc,mix(bc,haze,.38),aa(hw*.38-f*ls));
  
  float ww=w*.105,wh=w*.15;
  float n=max(floor(2.*hw*.86/ww),1.);
  float cw=2.*hw*.86/n;
  vec2 uv=vec2((f+hw*.86)/cw,(H-p.y-.008)/wh);
  vec2 wi=floor(uv),wf=(fract(uv)-.5)*vec2(cw,wh);
  if(uv.x>0.&&uv.x<n&&uv.y>0.){
    vec2 k=wi+vec2(i*17.+id*91.,id*13.);
    float r=h2(k),r2=h2(k+vec2(41.,7.)),r3=h2(k+vec2(5.,83.));
    float m=aa(box(wf,vec2(cw*.29,wh*.31),.0004));
    float on=step(r,lit)*io((T-2.3-r2*1.3)/.6);
    on*=mix(1.,.6+.4*cos(L*(.12+.2*r3)),step(.75,r2));
    vec3 wc=mix(C[4],sol(),.15+.6*r3);
    wc=mix(wc,C[3],step(.84,r3)*.7);
    wc=s_m(mix(C[0],C[1],r3),wc);
    bc=mix(bc,s_m(mix(bc,C[5],.2),mix(bc,haze,.22)),m*.7);
    bc=mix(bc,mix(wc,haze,.12),m*on*mix(.55,1.,M));
  }
  return mix(col,bc,aa(d));
}


vec3 s_city(vec2 p,float A){
  float sg=s_sg(),mx=sg*A*.19,z=mix(.8,1.25,Z);
  float in0=eo(T/1.8);
  vec3 hz=s_m(mix(C[0],C[1],.5),mix(C[2],C[3],.38));
  vec3 sky=mix(hz,s_m(mix(C[2],C[3],.1),mix(C[1],C[2],.45)),smoothstep(0.,.32,p.y));
  sky=mix(sky,s_m(mix(C[2],C[3],.38),mix(C[0],C[1],.6)),smoothstep(.25,.72,p.y));
  
  float up=eo((T-.3)/2.);
  vec2 m=p-vec2(mx,mix(.12,.44,up));
  float l=length(m);
  sky=mix(sky,s_m(C[0],C[3]),mix(.24,.34,M)*exp(-l*5.5)*up);
  sky=mix(sky,s_m(C[0],C[3]),.10*aa(l-.17)*up);
  sky=mix(sky,s_m(C[0],C[4]),.12*aa(l-.125)*up);
  vec3 mc=mix(sol(),C[4],.28*smoothstep(-.08,.08,-m.y));
  mc=mix(mc,C[4],.2*aa(length(m-vec2(.028,.022))-.017));
  mc=mix(mc,C[4],.2*aa(length(m-vec2(-.03,-.012))-.024));
  mc=mix(mc,C[4],.2*aa(length(m-vec2(.022,-.038))-.011));
  mc=s_m(mix(C[0],C[1],.2*smoothstep(-.08,.08,-m.y)),mc);
  sky=mix(sky,mc,aa(l-.083)*up);
  
  for(int k=0;k<3;k++){
    float f=float(k),x=p.x+L*(.004+.003*f)+f*3.7;
    float e=.5+.055*f-.05*n1(x*2.6+f*9.)-.022*abs(sin(x*(11.-2.*f)+2.*n1(x*3.)));
    e+=.09*smoothstep(.35,.0,abs(p.x-mx));
    e+=.35*(1.-eo((T-.5-.2*f)/1.8));
    vec3 cc=mix(mix(C[1],C[2],.42-.17*f),C[0],.12+.2*f);
    cc=s_m(mix(C[0],C[2],.14+.24*f),cc);
    cc=mix(cc,hz,.35*exp(-max(p.y-e,0.)*28.));
    sky=mix(sky,cc,aa(e-p.y)*.92);
  }
  vec3 col=mix(C[0],sky,in0);
  vec3 h=mix(C[0],hz,in0),md=mix(C[3],C[4],.45);
  col=s_layer(col,p,.075*z,.17,.20,1.,s_m(mix(C[2],md,.42),mix(C[2],C[1],.25)),h,.22,.5,mx);
  col=mix(col,h,.22*exp(-p.y*7.));
  col=s_layer(col,p+vec2(.03,0.),.108*z,.11,.21,2.,s_m(mix(C[2],md,.8),mix(C[1],C[2],.22)),mix(h,C[1],.35),.36,.9,mx);
  col=mix(col,h,.16*exp(-p.y*11.));
  col=s_layer(col,p,.15*z,.05,.19,3.,s_m(mix(md,C[5],.35),mix(C[0],C[1],.5)),s_m(mix(h,C[2],.7),mix(h,C[1],.68)),.42,1.3,mx);
  
  vec3 mu=s_m(mix(C[4],C[5],.45),mix(C[0],C[1],.25));
  col=mix(col,mu,aa(p.y-.011)*in0);
  float fx=(fract(p.x/.07)-.5)*.07,li=io((T-2.9)/1.);
  float ld=length(vec2(fx,p.y-.024));
  col=mix(col,mu,aa(box(vec2(fx,p.y-.012),vec2(.0008,.012),.0002))*in0);
  col=mix(col,C[4],.45*li*M*smoothstep(.022,0.,ld));
  col=mix(col,s_m(C[0],sol()),li*aa(ld-.0026));
  return col;
}

vec3 scene(vec2 p){
  float A=R.x/R.y,W=-.2,sg=s_sg(),li=io((T-3.)/1.1);
  float rain=io((T-2.4)/1.8),lm=li*M,in0=eo(T/1.8);
  vec3 col;
  if(p.y>W) col=s_city(vec2(p.x,p.y-W),A);
  else{
    float d=W-p.y,v=5./(d+.09);
    float r1=n2(vec2(p.x*7.+L*.1,v*2.6+L*.55))-.5;
    float r2=n2(vec2(p.x*22.-L*.15,v*5.5+L*.8))-.5;
    float px0=px;
    px=px0*2.+d*.004;
    col=vec3(0.);
    for(int k=0;k<3;k++){
      float f=float(k)-1.;
      vec2 q=vec2(p.x+(r1*.13+r2*.06)*d,d*(1.2+.09*f)+(r1*.22+r2*.12)*d);
      col+=s_city(vec2(q.x,max(q.y,0.)),A)/3.;
    }
    px=px0;
    col=mix(col,s_m(mix(C[0],mix(C[2],C[3],.24),in0),mix(C[0],C[1],.45)),.2+.45*smoothstep(0.,.3,d));
    float gl=smoothstep(.2,.42,r1*.6+r2*.6);
    float mp=exp(-abs(p.x-sg*A*.19)*9.);
    col=mix(col,s_m(C[0],mix(C[3],sol(),.5*mp)),gl*(.1+.45*mp)*eo((T-1.)/2.));
    
    for(int k=0;k<2;k++){
      float f=float(k);
      vec2 cs=vec2(.13,.042)*(1.+.5*f),g=vec2(p.x,d)/cs+f*vec2(.37,.51);
      vec2 id=floor(g),q=(fract(g)-.5)*cs;
      float ph=L*.38+h2(id+f*37.),c=fract(ph),am=(1.-c)*smoothstep(0.,.12,c);
      am*=step(h2(id+vec2(floor(ph)*3.,f*19.)),.55);
      float rr=length(vec2(q.x,q.y*3.2))-c*cs.x*.44;
      col=mix(col,s_m(C[0],mix(C[3],sol(),.45)),aa(abs(rr)-.0011)*am*.5*rain*smoothstep(0.,.05,d));
    }
    col=mix(col,s_m(C[0],C[4]),.25*exp(-d*160.)*li);
  }
  
  float dn=.45*(1.-eo((T-1.7)/1.5));
  vec2 g=vec2((p.x+sg*A*.27)*sg,p.y+.4+dn);
  vec3 dk=s_m(mix(C[4],C[5],.6),mix(C[0],C[1],.12)),wm=mix(C[4],sol(),.35);
  float str=exp(-abs(g.x-.055+(n2(vec2(p.x*9.,p.y*70.+L*.7))-.5)*.05)*32.);
  col=mix(col,wm,.5*str*lm*smoothstep(-.01,-.04,g.y));
  
  float cy=.243-g.y,cone=smoothstep(.0,.05,.018+cy*.42-abs(g.x-.055));
  col=mix(col,wm,.3*lm*cone*step(0.,cy)*step(0.,g.y)*(1.-.75*sat(cy/.243)));
  float hd=length(g-vec2(.055,.238));
  col=mix(col,wm,.5*lm*exp(-hd*17.));
  float pe=g.x-A*.13;
  float pier=max(pe,abs(g.y+.009)-.009);
  float pc=(fract(g.x/.1)-.5)*.1;
  float pil=max(max(abs(pc)-.0065,g.y),pe+.01);
  col=mix(col,mix(dk,C[1],.2),aa(pil));
  col=mix(col,dk,aa(pier));
  float lit=exp(-abs(g.x-.055)*11.);
  col=mix(col,mix(C[2],wm,lit*lm),aa(max(pe,abs(g.y+.0012)-.0012))*(.35+.6*lit*lm));
  
  float lp=box(g-vec2(0.,.125),vec2(.0028,.127),.001);
  lp=min(lp,box(g-vec2(0.,.012),vec2(.007,.013),.002));
  lp=min(lp,box(g-vec2(.028,.25),vec2(.031,.0022),.001));
  lp=min(lp,box(g-vec2(.055,.246),vec2(.016,.005),.003));
  lp=min(lp,box(g-vec2(A*.13-.025,.009),vec2(.006,.011),.003));
  lp=min(lp,box(g-vec2(A*.13-.025,.019),vec2(.0095,.003),.002));
  col=mix(col,dk,aa(lp));
  col=mix(col,mix(dk,s_m(C[1],sol()),li),aa(box(g-vec2(.055,.2395),vec2(.012,.0022),.001)));
  
  vec2 q=(g-vec2(.062,0.))/1.3;
  float sw=.0006*sin(L*.7);
  float b=box(vec2(abs(q.x)-.0052,q.y-.016),vec2(.0027,.016),.001);
  b=min(b,max(abs(q.x)-mix(.0155,.008,sat((q.y-.024)/.042)),abs(q.y-.046)-.022));
  b=min(b,length(q-vec2(0.,.0755))-.0075);
  b=min(b,box(q-vec2(.011+sw,.074),vec2(.0008,.024),.0004));
  col=mix(col,s_m(mix(C[5],C[4],.15),mix(dk,C[1],.25)),aa(b*1.3));
  vec2 u=q-vec2(.006+sw,.084);
  float um=max(length(u*vec2(1.,1.15))-.037,.0045*abs(cos(u.x*127.))-u.y);
  um=min(um,box(u-vec2(0.,.034),vec2(.0009,.006),.0004));
  float ut=smoothstep(.004,.034,u.y);
  vec3 uc=mix(mix(C[3],C[1],.3),mix(C[4],sol(),.25*li),ut);
  uc=s_m(mix(mix(C[3],C[5],.22),mix(C[3],C[0],.1),ut),uc);
  uc=mix(uc,s_m(C[5],C[1]),.3*aa(abs(abs(u.x)-.0125*(1.-u.y*14.*u.y))*1.3-.0006));
  col=mix(col,uc,aa(um*1.3));
  
  vec3 rd=mix(C[0],mix(C[3],C[4],.5),smoothstep(0.,.25,p.y));
  for(int k=0;k<3;k++){
    float f=float(k),w=.017+.017*f;
    float x=(p.x-p.y*.13)/w+f*13.3,c=floor(x),a=h1(c+f*71.);
    float v=p.y*(5.-1.1*f)+L*(1.5+.35*f)*(.8+.4*a)+a*17.;
    float r=h2(vec2(c+f*29.,floor(v))),y=fract(v);
    float dx=abs(fract(x)-.3-.4*r)*w;
    float len=.35+.35*a;
    float s=aa(dx-.0005-.0003*f)*smoothstep(0.,.03,y)*sat(1.-y/len)*step(r,.55);
    vec3 rc=s_m(rd,mix(mix(C[3],sol(),.55),wm,li*exp(-hd*9.)));
    col=mix(col,rc,s*rain*(.2+.09*f+.3*lm*exp(-hd*11.)));
  }
  float vg=smoothstep(.55,1.15,length(p*vec2(1.1/max(A,.3),1.1))*1.5);
  return mix(col,s_m(mix(C[2],C[3],.35),C[0]),mix(.22*in0,.45,M)*vg);
}
