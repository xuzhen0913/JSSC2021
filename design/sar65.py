"""Generate Spectre decks and Virtuoso SKILL in an empty work directory.
TS65_MODEL is the path to the licensed TT/RTMOM model file.
This generator does not start Cadence or edit any OpenAccess cells.
"""

import os,math,re,subprocess as sp
write=lambda f,s:open(f,'w').write(s)
tt='include "'+os.environ.get("TS65_MODEL","crn65gplus_2d5_lk_v1d0.scs")+'" section=tt\n'
head='simulator lang=spectre\nglobal 0\n'+tt+'VDD (vdd 0) vsource dc=1.1\n'
def mos(name,d,g,s,p,w):
 return 'M%s (%s %s %s %s) %sch_mac l=60n w=%.10gn nf=1 multi=1\n'%(name,d,g,s,'vdd' if p else 'vss','p' if p else 'n',w)
def inv(n,i,o,k=1):return mos(n+'n',o,i,'vss',0,200*k)+mos(n+'p',o,i,'vdd',1,400*k)
def pulse(n,delay,width,period=100):
 return 'V%s (%s 0) vsource type=pulse val0=0 val1=1.1 delay=%.10gn rise=40p fall=40p width=%.10gn period=%.10gn\n'%(n,n,delay,width,period)
def clocks():
 return pulse('rst',0.1,23)+''.join(pulse('w%d'%i,31.5+7*i,1) for i in range(10))
def seq(prefix,n=10):return ' '.join(prefix+str(i) for i in range(n))
ports='dp dn rst '+seq('w')+' '+seq('a')+' '+seq('b')+' vdd vss'
logic='subckt SAR65_logic '+ports+'\n'
for i in range(10):logic+='X%d (dp dn rst w%d a%d b%d vdd vss) SAR65_bit\n'%(i,i,i,i)
logic+='ends SAR65_logic\n'
def ideal():
 fb='+'.join('(V(a%d)-V(b%d))/%d'%(i,i,2**(i+1)) for i in range(9))
 return 'BP (ip 0) bsource v=0.55+0.5*(V(vin)-('+fb+'))\nBN (im 0) bsource v=1.1-V(ip)\n'
def stim(values):
 return 'Vin (vin 0) vsource type=pwl wave=['+' '.join('%.10gn %.12g %.10gn %.12g'%(100*i,x,100*i+99.8,x) for i,x in enumerate(values))+']\n'
def tran(t,save,step=0.1):
 return 'opts options save=selected reltol=1e-4 vabstol=1u\nsave '+save+'\ntran tran stop=%.10gn strobeperiod=%.10gn strobeoutput=strobeonly maxstep=1n\n'%(t,step)
def test(values,comp=None):
 c=comp if comp else """BCP (qp 0) bsource i=(V(clk)>0.55 ? (V(qn)>0.55 && V(ip)>V(im) ? V(qp)*0.001 : 0) : (V(qp)-1.1)*0.001)
BCN (qn 0) bsource i=(V(clk)>0.55 ? (V(qp)>0.55 && V(ip)<=V(im) ? V(qn)*0.001 : 0) : (V(qn)-1.1)*0.001)
CP (qp 0) capacitor c=20f
CN (qn 0) capacitor c=20f
BDP (dp 0) bsource v=1.1-V(qp)
BDN (dn 0) bsource v=1.1-V(qn)
"""
 return head+logic+clocks()+stim(values)+ideal()+c+('Vclk (clk 0) vsource type=pwl wave=['+' '.join('%.10gn 0 %.10gn 1.1 %.10gn 1.1 %.10gn 0'%(t,t+.04,t+4,t+4.04) for j in range(len(values)) for t in range(29+100*j,97+100*j,7))+']\n')+'XL ('+ports[:-3]+'0) SAR65_logic\n'+tran(len(values)*100,'vin ip im dp dn '+seq('a')+' '+seq('b'),1)
codes=[0,1,102,255,256,341,510,511,512,513,682,767,768,920,1022,1023]
vs=[1.1*((i+.5)/512-1) for i in codes]


def nand(n,x,y,z):
 # Active-low set and reset inputs feed a static cross-coupled NAND latch.
 return mos(n+'a',z,x,n+'s',0,400)+mos(n+'b',n+'s',y,'vss',0,400)+mos(n+'c',z,x,'vdd',1,400)+mos(n+'d',z,y,'vdd',1,400)
bit='subckt SAR65_bit dp dn rst w a b vdd vss\n'+inv('r','rst','rb',2)
for x,y in [('a','dp'),('b','dn')]:
 bit+=nand(x+'s',y,'w',x+'set')+nand(x+'l',x+'set',x+'qb',x+'q')+nand(x+'h',x+'q','rb',x+'qb')+inv(x+'o',x+'qb',x,4)
logic=bit+'ends SAR65_bit\n'+logic
assert 'capacitor' not in logic


def fold(s):
 def change(m):
  w=int(m[1]);n=next(a for a in [1,2,4,6,8,10,12,16,20,24,32,48,64,96] if w<=1000*a and w%(a*5)==0)
  return 'w=%dn nf=%d multi=1'%(w,n)
 return re.sub(r'w=(\d+)n nf=1 multi=1',change,s)
logic=fold(logic)
cmp='subckt SAR65_cmp ip im clk dp dn vdd vss\n'+mos('tail','tail','clk','vss',0,2000)
for x,y,i,o in [('p','n','ip','dp'),('n','p','im','dn')]:
 cmp+=mos(x+'in','s'+x,i,'tail',0,2400)+mos(x+'l','q'+x,'q'+y,'s'+x,0,1000)+mos(x+'p','q'+x,'q'+y,'vdd',1,1000)+mos(x+'r','s'+x,'clk','vdd',1,600)+mos(x+'z','q'+x,'clk','vdd',1,600)+inv(x+'o','q'+x,o,4)
cmp+='ends SAR65_cmp\n'
ci=cmp+'XC (ip im clk dp dn vdd 0) SAR65_cmp\n'
diff=[-1,-.1,-.001,-.0001,-.00001,.00001,.0001,.001,.1,1]
def ct2():
 s=head+ci+pulse('clk',1,4,7)+logic+'XL ('+ports[:-3]+'0) SAR65_logic\nVrst (rst 0) vsource dc=1.1\n'+''.join('Vw%d (w%d 0) vsource dc=0\n'%(i,i) for i in range(10))
 for n,k in [('ip',1),('im',-1)]:
  s+='V'+n+' ('+n+' 0) vsource type=pwl wave=['+' '.join('%gn %.10f %gn %.10f'%(j*7,.55+k*x/2,j*7+6.9,.55+k*x/2) for j,x in enumerate(diff))+']\n'
 return s+tran(70,'ip im clk dp dn XC.qp XC.qn',.005)
def cm():
 rs=read('cmp')
 for j,x in enumerate(diff):
  r=rs[j*1400:(j+1)*1400];out='dp' if x>0 else 'dn'
  print(x,round(r[900]['dp'],3),round(r[900]['dn'],3),next((5*k for k,t in enumerate(r[204:]) if t[out]>.55),None),next((5*k for k,t in enumerate(r[1012:]) if max(t['dp'],t['dn'])<.11 and min(t['XC.qp'],t['XC.qn'])>.99),None))

cmp=fold(cmp)
ci=cmp+'XC (ip im clk dp dn vdd 0) SAR65_cmp\n'


N=512
K=31
sine=[1.1*.999*math.sin(2*math.pi*K*j/N+.171) for j in range(N)]
def fftdeck():
 return test(sine,ci).replace('strobeperiod=1n','strobedelay=99n strobeperiod=100n').replace('reltol=1e-4','reltol=3e-4')
def export(tag):
 rs=read(tag)[1:N+1]
 lines=['sample,vin,code,negative']
 for j,r in enumerate(rs):lines.append('%d,%.12g,%d,%d'%(j,r['vin'],decode(r),decode(r,'b')))
 write(tag+'.csv','\n'.join(lines)+'\n')
 print(len(rs),sum(decode(r)+decode(r,'b')!=1023 for r in rs))



dports='inp inn cm rst acq '+seq('a',9)+' '+seq('b',9)+' ip im vdd vss'
coreports='inp inn cm rst acq clk '+seq('w')+' '+seq('a')+' vdd vss'
def tg(n,x,y,g,gb,w):
 return mos(n+'n',x,g,y,0,w)+mos(n+'p',x,gb,y,1,w*2)
newports=coreports.replace('vdd vss','b9 vdd vss')
def mom(n=8,samp=16):
 # Each bank uses an integer number of identical three-terminal PDK cells.
 def bank(label,u,v,count):
  return 'C%s (%s %s vss) crtmom nv=%d nh=%d w=100n s=100n stm=5 spm=7 mf=%d mismatchflag=0\n'%(label,u,v,n,n,count)
 unit='subckt SAR65_drive a b cm lo hi vdd vss\n'+inv('a','a','na',4)+inv('b','b','nb',4)
 unit+=mos('1','eq','a','vss',0,600)+mos('2','eq','b','vss',0,600)+mos('3','eq','a','ser',1,1200)+mos('4','ser','b','vdd',1,1200)+inv('e','eq','neq',4)
 for d,u,v in [('lo','a','nb'),('hi','b','na')]:
  unit+=mos(d+'d',d,u,'vss',0,1600)+mos(d+'u',d,v,'vdd',1,3200)+tg(d+'c',d,'cm','eq','neq',1600)
 unit+='ends SAR65_drive\n'
 dac=unit+'subckt SAR65_dac '+dports+'\n'+inv('rst','rst','rb',8)+inv('acq','acq','ab',16)
 for i in range(9):
  dac+='XD%d (a%d b%d cm lo%d hi%d vdd vss) SAR65_drive\n'%(i,i,i,i,i)
 for o,b,vin in [('ip','lo','inn'),('im','hi','inp')]:
  dac+=tg(o+'r',o,'cm','rst','rb',8000)+tg(o+'s',o+'s',vin,'acq','ab',samp*1000)+tg(o+'c',o+'s','cm','ab','acq',8000)
  dac+=bank(o+'S',o,o+'s',512)+bank(o+'D',o,'cm',1)
  for i in range(9):dac+=bank(o+str(i),o,b+str(i),2**(8-i))
 dac+='ends SAR65_dac\n'
 core='subckt SAR65_core '+newports+'\nXL ('+ports+') SAR65_logic\nXC (ip im clk dp dn vdd vss) SAR65_cmp\nXD ('+dports+') SAR65_dac\nends SAR65_core\n'
 return fold(dac+core)
def real(values,n,samp):
 s=fftdeck()
 return head+logic+cmp+mom(n,samp)+clocks()+pulse('acq',0.1,24)+stim(values)+'Vcm (cm 0) vsource dc=0.55\nVinp (inp 0) bsource v=0.55+0.5*V(vin)\nVinn (inn 0) bsource v=0.55-0.5*V(vin)\nX0 ('+coreports[:-3]+'0) SAR65_core\n'+s[s.index('Vclk '):s.rindex('XL (dp')]+tran(len(values)*100,'vin '+seq('a')+' '+' '.join('X0.b'+str(i) for i in range(10)),100).replace('strobeperiod','strobedelay=99n strobeperiod').replace('reltol=1e-4','reltol=3e-4')


def continuous(n,samp):
 s=real(sine,n,samp)
 src='Vin (vin 0) vsource type=sine dc=0 ampl=1.0989 freq=605468.75 sinephase=%.10g'%(180*.171/math.pi-360*605468.75*23.12e-9)
 return re.sub('Vin \\(vin 0\\).*',src,s)


def core(n=8,samp=16):
 s=continuous(n,samp).replace(tt,tt+tt.replace('section=tt','section=tt_rtmom'))
 s=s.replace(coreports[:-3]+'0)',newports[:-3]+'0)').replace('X0.b9','b9')
 assert ' capacitor ' not in s and 'crtmom' in s
 return s


def props_for(cell,pr):
 # PDK CDF uses w per finger and wf total. Spectre uses w total.
 t=dict(x.split('=') for x in pr.split())
 if cell=='crtmom':
  return dict(nv=t['nv'],nh=t['nh'],w=t['w'],sp=t['s'],StartMn=t['stm'],StopMn=t['spm'],m=t['mf'])
 return dict(wf=t['w'],w=str(int(t['w'][:-1])//int(t['nf']))+'n',fingers=t['nf'],nf=t['nf'],l=t['l'])
def cells(text):
 for line in text.splitlines():
  if line[0] in 'MC':
   id,nodes,cell,pr=re.match(r'(\w+) \((.*?)\) (\w+)(.*)',line).groups()
   yield id,cell,props_for(cell,pr)
def layoutprobe(text):
 out='cv=dbOpenCellViewByType("SAR_DEMO" "SAR65_geomCheck" "layout" "maskLayout" "w")\n'
 seen=set()
 for i,(name,cell,prop) in enumerate(cells(text)):
  params=' '.join('("%s" "string" "%s")'%(k,v) for k,v in prop.items() if k not in ['nf','m'])
  if (cell,params) in seen:continue
  seen.add((cell,params))
  out+='m=dbOpenCellViewByType("tsmcN65" "%s" "layout" "" "r")\n'%cell
  out+='ii=dbCreateParamInst(cv m nil list(%d 0) "R0" 1 \'(%s))\n'%(i*20,params)
  out+='printf("SIZE %s %s %%L %%L %%L\\n" ii~>master~>bBox length(ii~>master~>shapes) ii~>master~>terminals~>name)\n'%(cell,name)
 return out+'dbPurge(cv)\n'


import json
sk="""L="SAR_DEMO"
procedure(port(name dir xx yy)
 let((master pin)
 master=dbOpenCellViewByType("basic" if(dir=="input" then "ipin" else "opin") "symbol" "" "r")
 schCreatePin(cv master name dir nil list(xx yy) "R0")
 ))
procedure(syPort(name dir xx yy)
 let((net tr fig pin sign)
 sign=if(dir=="input" then 1 else -1)
 net=dbMakeNet(sy name)
 tr=dbCreateTerm(net name dir)
 fig=dbCreateRect(sy list("pin" "drawing") list(list(xx-0.03125 yy-0.03125) list(xx+0.03125 yy+0.03125)))
 pin=dbCreatePin(net fig)
 dbCreateLine(sy list("device" "drawing") list(list(xx yy) list(xx+sign*0.25 yy)))
 dbCreateLabel(sy list("device" "drawing") list(xx+sign*0.3125 yy) name if(sign==1 then "centerLeft" else "centerRight") "R0" "roman" 0.09375)
 ))
procedure(inst(lib cell id x y pairs props)
 let((m obj t1 pt pt2 wire sign dx dy)
 m=dbOpenCellViewByType(lib cell "symbol" "" "r")
 obj=dbCreateInst(cv m id list(x y) "R0")
 foreach(pair props dbReplaceProp(obj car(pair) "string" cadr(pair)))
 when(lib=="tsmcN65"
   cdfgData=cdfGetInstCDF(obj)
   param=cdfFindParamByName(cdfgData if(cell=="crtmom" then "nh" else "fingers"))
   when(param->callback errset(evalstring(param->callback) t))
   foreach(pp cdfgData->parameters when(pp->value && stringp(pp->value) && pp->value != pp->defValue dbReplaceProp(obj pp->name "string" pp->value)))
   printf("CDFREAD %s %L %L %L\\n" id cdfgData->w->value cdfgData->wf->value cdfgData->c->value)
 )
 foreach(pair pairs
 t1=car(setof(tt m~>terminals tt~>name==car(pair)))
 pt=dbTransformPoint(centerBox(car(t1~>pins)~>fig~>bBox) obj~>transform)
 dx=0.0 dy=0.0
 cond((lib==L dx=if(t1~>direction=="input" then -0.5 else 0.5))
 ((car(pair)=="G") dx=-0.625)
 (member(car(pair) list("B" "BULK")) dx=0.75)
 (t dy=if(yCoord(pt)>yCoord(centerBox(obj~>bBox)) then 0.375 else -0.375)))
 pt2=list(xCoord(pt)+dx yCoord(pt)+dy)
 wire=car(schCreateWire(cv "draw" "direct" list(pt pt2) 0.0625 0.0625 0))
 schCreateWireLabel(cv wire pt2 cadr(pair) "centerCenter" "R0" "stick" 0.09375 nil)
 )))
"""
def pairs(a,b):return "'("+' '.join('("%s" "%s")'%z for z in zip(a,b))+')'
def draw(text):
 out=sk; pins={}
 for name,args,body in re.findall(r'subckt (\w+) (.*?)\n(.*?)ends \w+',text,re.S):
  pins[name]=args.split()
  outputs={'SAR65_drive':['lo','hi'],'SAR65_bit':['a','b'],'SAR65_logic':(seq('a')+' '+seq('b')).split(),'SAR65_cmp':['dp','dn'],'SAR65_dac':['ip','im'],'SAR65_core':seq('a').split()+['b9']}[name]
  ins=[n for n in pins[name] if n not in outputs]
  H=max(len(ins),len(outputs))*.25+.5
  out+='sy=dbOpenCellViewByType(L "%s" "symbol" "schematicSymbol" "w")\n'%name
  out+='dbCreateRect(sy list("device" "drawing") list(0.25:0 2.75:%g))\n'%H
  out+='dbCreateLabel(sy list("device" "drawing") list(1.5 %g) "%s" "centerCenter" "R0" "roman" 0.125)\n'%(H+.1875,name)
  for x,arr,d in [(0,ins,'input'),(3,outputs,'output')]:
   for j,n in enumerate(arr):out+='syPort("%s" "%s" %s %g)\n'%(n,d,x,H-.375-j*.25)
  out+='dbSave(sy) dbClose(sy)\ncv=dbOpenCellViewByType(L "%s" "schematic" "schematic" "w")\n'%name
  for x,arr,d in [(-4,ins,'input'),(-2,outputs,'output')]:
   for j,n in enumerate(arr):out+='port("%s" "%s" %s %g)\n'%(n,d,x,-j*.375)
  for j,line in enumerate(body.strip().splitlines()):
   id,nodes,cell,pr=re.match(r'(\w+) \((.*?)\) (\w+)(.*)',line).groups()
   props='nil';lib='SAR_DEMO';x=j%4*3;y=-(j//4)*2
   if id[0]=='M':
    lib='tsmcN65'; terms='D G S B'.split()
    d=props_for(cell,pr);props=pairs(d.keys(),d.values())
   elif id[0]=='C':
    lib='tsmcN65';terms=['PLUS','MINUS','BULK']
    d=props_for(cell,pr);props=pairs(d.keys(),d.values())
   else:
    terms=pins[cell];x=j%3*6+(14 if name=='SAR65_dac' else 0);y=-7-(j//3)*7
   assert len(terms)==len(nodes.split())
   out+='inst("%s" "%s" "%s" %g %g %s %s)\n'%(lib,cell,id,x,y,pairs(terms,nodes.split()),props)
  out+='schCheck(cv)\nprintf("BUILT %s %%d %%d %%d\\n" length(cv~>instances) length(cv~>nets) length(cv~>markers))\ndbSave(cv) dbClose(cv)\n'%name
 return out


def tb(adc):
 name='SAR65_TB' if adc else 'SAR65_cmp_TB'
 out=sk+'cv=dbOpenCellViewByType(L "%s" "schematic" "schematic" "w")\n'%name
 terms=newports if adc else 'ip im clk dp dn vdd vss'
 out+='inst("SAR_DEMO" "%s" "DUT" 0 -5 %s nil)\n'%('SAR65_core' if adc else 'SAR65_cmp',pairs(terms.split(),terms.replace('vss','gnd!').split()))
 src=[('vdc','vdd',{'vdc':'1.1'})]
 def pwl(points,period=None):
  d={'tvpairs':str(len(points))}
  for j,(t,x) in enumerate(points):d['t%d'%(j+1)]='%gn'%t;d['v%d'%(j+1)]='%.10g'%x
  if period:d['pwlperiod']=period
  return d
 def pulse1(n,t,w,p):
  src.append(('vpulse',n,dict(v1='0',v2='1.1',tr='40p',tf='40p',per='%gn'%p,td='%gn'%t,pw='%gn'%w)))
 if adc:
  src.append(('vdc','cm',{'vdc':'550m'}))
  for n,phase in [('inp',4.758140797),('inn',184.758140797)]:src.append(('vsin',n,dict(vo='550m',va='549.45m',freq='605468.75',sinephase=str(phase))))
  pulse1('rst',.1,23,100);pulse1('acq',.1,24,100)
  for j in range(10):pulse1('w%d'%j,31.5+7*j,1,100)
  src.append(('vpwl','clk',pwl([(0,0)]+[(t+dt,y) for t in range(29,97,7) for dt,y in [(0,0),(.04,1.1),(4,1.1),(4.04,0)]]+[(100,0)],'100n')))
 else:
  pulse1('clk',1,4,7)
  for n,k in [('ip',1),('im',-1)]:src.append(('vpwl',n,pwl([(7*j+dt,.55+k*x/2) for j,x in enumerate(diff) for dt in [0,6.9]])))
  nets=ports.replace('vss','gnd!').replace('rst','vdd').split()
  nets=['gnd!' if n.startswith('w') else n for n in nets]
  out+='inst("SAR_DEMO" "SAR65_logic" "LOAD" 0 -13 '+pairs(ports.split(),nets)+' nil)\n'
  for j,n in enumerate((seq('a')+' '+seq('b')).split()):out+='port("%s" "output" -4 %g)\n'%(n,-j*.375)
 for j,(cell,n,d) in enumerate(src):
  out+='inst("analogLib" "%s" "I%s" %d %d %s %s)\n'%(cell,n,6+3*(j%5),-2*(j//5),pairs(['PLUS','MINUS'],[n,'gnd!']),pairs(d.keys(),d.values()))
 out+='inst("analogLib" "gnd" "G0" 6 -9 '+pairs(['gnd!'],['gnd!'])+' nil)\n'
 for j,n in enumerate(seq('a').split()+['b9'] if adc else ['dp','dn']):out+='port("%s" "output" -2 %g)\n'%(n,-j*.375)
 return out+'schCheck(cv)\nprintf("TEST %s %%d\\n" length(cv~>markers))\ndbSave(cv) dbClose(cv)\n'%name


def verify(text):
 out='L="SAR_DEMO"\n'
 for name,args,body in re.findall(r'subckt (\w+) (.*?)\n(.*?)ends \w+',text,re.S):
  out+='cv=dbOpenCellViewByType(L "%s" "schematic" "" "r")\n'%name
  out+='printf("VIEW %s %d %d\\n" length(cv~>terminals) length(cv~>markers))\n'.replace('%s',name)
  out+='foreach(ob cv~>instances when(ob~>instTerms printf("PIN %s %s" ob~>name ob~>master~>cellName) foreach(tt ob~>instTerms printf(" %s=%L" tt~>term~>name tt~>net~>name)) printf("\\n")))\ndbClose(cv)\n'
 return out
def compare(tag,text):
 lines=[x[3:].strip() for x in open(tag+'.log') if x.startswith('\\o VIEW') or x.startswith('\\o PIN')]
 actual={};errors=[];pins={};count=0
 for l in lines:
  fields=l.replace('"','').split()
  if fields[0]=='VIEW':name=fields[1];print(l)
  elif len(fields)>2:actual[name,fields[1]]=dict(x.split('=') for x in fields[3:] if '=' in x)
 for name,args,body in re.findall(r'subckt (\w+) (.*?)\n(.*?)ends \w+',text,re.S):
  pins[name]=args.split()
  for line in body.strip().splitlines():
   id,nodes,cell,pr=re.match(r'(\w+) \((.*?)\) (\w+)(.*)',line).groups()
   terms='D G S B'.split() if id[0]=='M' else ['PLUS','MINUS','BULK'] if id[0]=='C' else pins[cell]
   expected=dict(zip(terms,nodes.split()));count+=1
   if actual.get((name,id))!=expected:errors.append((name,id,actual.get((name,id)),expected))
 print(count,len(errors),errors[:2]);assert not errors

def propcheck(text):
 s=verify(text)
 for name,body in re.findall(r'subckt (\w+) [^\n]+\n(.*?)ends \w+',text,re.S):
  s+='cv=dbOpenCellViewByType(L "%s" "schematic" "" "r")\n'%name
  for id,model,pp in cells(body):
   s+='ob=car(setof(i cv~>instances i~>name=="%s")) c=cdfGetInstCDF(ob)\n'%id
   for k,val in pp.items():
    s+='printf("PROP %s %s %s %s %%s\\n" c->%s->value)\n'%(name,id,k,val,k)
  s+='dbClose(cv)\n'
 return s
def verify_sizes(tag):
 def num(s):
  if s[-1] in 'num':return float(s[:-1])*{'n':1e-9,'u':1e-6,'m':1e-3}[s[-1]]
  return float(s)
 rows=[l.split()[2:] for l in open(tag+'.log') if l.startswith('\\o PROP ')]
 bad=[r for r in rows if not math.isclose(num(r[-1]),num(r[-2]),rel_tol=1e-6)]
 print('CDF',len(rows),len(bad),bad[:4])


def read(tag):
 rows=[]
 with open(tag+'.raw/tran.tran.tran') as file:
  for l in file:
   if l.strip()=='VALUE':break
  for l in file:
   if l.startswith('"'):
    if len(l.split())<2:break
    n,x=l.split()[:2];n=n.strip('"').replace("X0.","")
    if n=='time':rows.append({})
    try:rows[-1][n]=float(x)
    except ValueError:break
 return rows
def decode(r,k='a'):return sum(2**(9-i) for i in range(10) if r[k+str(i)]>.55)
def check(tag):
 rs=read(tag)
 print([(decode(r),decode(r,'b')) for r in rs[99::100]][:18])

def status(tag):
 rs=[r for r in read(tag)[1:513] if 'b9' in r]
 errors=[(j,decode(r)-int(512+r['vin']*512/1.1)) for j,r in enumerate(rs) if decode(r)!=int(512+r['vin']*512/1.1)]
 print(len(rs),len(errors),errors[:15],sum(decode(r)+decode(r,'b')!=1023 for r in rs))


def ct_export(tag,k=31):
 rs=read(tag)[1:513]
 assert len(rs)==512
 lines=['sample,vin,code,negative,sampleVin']
 for j,r in enumerate(rs):
  val=1.0989*math.sin(.171+2*math.pi*j*k/512)
  lines.append('%d,%.12g,%d,%d,%.12g'%(j,r['vin'],decode(r),decode(r,'b'),val))
 write(tag+'.csv','\n'.join(lines)+'\n')
 print(len(rs),sum(decode(r)+decode(r,'b')!=1023 for r in rs))

def decks():
 return {'gear64':core(8,16).replace('stop=51200n','stop=6400n method=gear2only').replace('reltol=3e-4','reltol=1e-4'),
         'mos_logic':test(vs),'cmp':ct2(),'mos_ideal':fftdeck(),
         'mom8':core(8,16),'mom10':core(10,24)}

def emit(n=8):
 full=logic+cmp+mom(n,24 if n==10 else 16)
 for name,deck in decks().items():
  with open(name+'.scs','x',newline='\n') as f:f.write(deck)
 for name,src in [('devices',draw(full)),('benches',tb(False)+tb(True)),
                  ('geometry',layoutprobe(full)),('verify',propcheck(full))]:
  with open(name+'.il','x',newline='\n') as f:f.write(src+'\nexit()\n')

if __name__=='__main__':
 import argparse
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--unit',type=int,choices=[8,10],default=8)
 parser.add_argument('--extract',action='store_true')
 options=parser.parse_args()
 if options.extract:
  check('mos_logic')
  cm()
  export('mos_ideal')
  for name in ('mom8','mom10'):ct_export(name)
 else:emit(options.unit)
