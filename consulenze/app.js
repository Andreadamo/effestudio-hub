// Consulenze Effestudio
{
const C=window.CON,$=i=>document.getElementById(i),E=s=>String(s??'').replace(/[&<>"']/g,c=>'&#'+c.charCodeAt()+';');
const ls={get:k=>{try{return localStorage.getItem(k)}catch(e){return null}},set:(k,v)=>{try{v==null?localStorage.removeItem(k):localStorage.setItem(k,v)}catch(e){}}};
// stesso accesso PIN di Check Pulizie (pul-tok / pul-me)
let tok=ls.get('pul-tok')||'';
const S={v:'slot',d:null,pg:0,sd:null,q:'',qd:0,re:null,busy:false,t:null};
const CO={Luca:'#1d4ed8',Leonardo:'#4b5563',Alessandro:'#0e7490',Simone:'#15803d',Davide:'#0d6e7a',Ismael:'#c2410c',Giovanni:'#7c3aed',Erika:'#be185d',Francesco:'#a16207',Giuseppe:'#6d28d9',Andrea:'#55504a'};
const GG=['domenica','lunedì','martedì','mercoledì','giovedì','venerdì','sabato'],MM=['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'];
const PP=p=>p.split(' ')[0],av=p=>`<span class="av" aria-hidden="true" style="background:${CO[PP(p)]||'#555'}">${E(p.slice(0,2))}</span>`;
const h=x=>Math.floor(x)+':'+String(Math.round(x%1*60)).padStart(2,'0'),hm=t=>{const[a,b]=String(t||'0:0').split(':');return +a+b/60};
const iso=d=>d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0'),dt=g=>new Date(g+'T12:00:00'),piu=(g,n)=>{const d=dt(g);d.setDate(d.getDate()+n);return iso(d)};
const day=g=>{const d=dt(g);return GG[d.getDay()]+' '+d.getDate()+' '+MM[d.getMonth()]},dow=g=>(dt(g).getDay()+6)%7,corto=g=>{const d=dt(g);return GG[d.getDay()].slice(0,3)+' '+d.getDate()};
const festa=g=>{const m=g.slice(5);if(['01-01','01-06','04-25','05-01','06-02','08-15','11-01','12-08','12-25','12-26'].includes(m))return true;
 const y=+g.slice(0,4),a=y%19,b=y/100|0,c=y%100,d=b/4|0,e=b%4,f=(b+8)/25|0,k=(b-f+1)/3|0,i=(19*a+b-d-k+15)%30,l=(32+2*e+2*(c/4|0)-i-c%4)%7,n=(a+11*i+22*l)/451|0,t=i+l-7*n+114,p=y+'-'+String(t/31|0).padStart(2,'0')+'-'+String(t%31+1).padStart(2,'0');return g===piu(p,1)};
const oggi=()=>S.d?.oggi||iso(new Date()),ora=()=>{const n=new Date();return n.getHours()+n.getMinutes()/60};
let DD=[];const giorni=()=>{if(DD.o!==oggi()){DD=[];for(let i=0;i<28;i++){const g=piu(oggi(),i);if(dow(g)<6)DD.push(g)}DD.o=oggi()}return DD};
const io=()=>S.d.me,adm=()=>!!S.d.admin,per=p=>S.d.persone.find(x=>x.p===p),attiva=c=>c.st==='wait'||c.st==='ok';
const mio=()=>per(io());

/* ---------- rete ---------- */
async function rpc(fn,a){let r;try{r=await fetch(C.URL+'/rest/v1/rpc/'+fn,{method:'POST',headers:{apikey:C.KEY,'Content-Type':'application/json'},body:JSON.stringify(a||{})})}catch(e){throw new Error('Sei senza rete: riprova')}
 const t=await r.text(),j=t?JSON.parse(t):null;if(!r.ok){const m=j?.message||'Errore '+r.status;if(/Accesso scaduto/.test(m)){tok='';ls.set('pul-tok',null);login()}throw new Error(m)}return j}
function usa(d){S.d=d;S.t=null;if(d.orari)turni(d.orari);draw()}
async function load(){const d=await rpc('con_load',{p_token:tok});const k=JSON.stringify(d);if(k!==S.raw){S.raw=k;ls.set('con-data',k);usa(d)}$('stato').textContent='Aggiornato alle '+new Date().toTimeString().slice(0,5);orari()}
async function fa(fn,a,msg,l,f){if(S.busy)return false;S.busy=true;document.querySelectorAll('#dl button,#add button').forEach(b=>b.disabled=true);
 try{const r=await rpc(fn,{p_token:tok,...a});await load();if(msg)toast(msg,l,f);return r||true}catch(e){toast(e.message);load().catch(()=>{});return false}finally{S.busy=false;document.querySelectorAll('#dl button,#add button').forEach(b=>b.disabled=false)}}
let oa=0;async function orari(){if(Date.now()-oa<6e5)return;oa=Date.now();try{const r=await fetch(C.ORARI,{method:'POST',headers:{'Content-Type':'text/plain;charset=utf-8'},body:JSON.stringify({fn:'api_load',args:[]}),redirect:'follow',cache:'no-store'}),j=await r.json();if(j.ok===false)throw 0;const d=j.data||j,
 o={trainers:d.trainers.map(t=>({id:t.id,name:t.name})),slots:d.slots.map(s=>({t:s.trainerId,day:+s.day,a:s.start,b:s.end,site:s.site,f:s.validFrom,u:s.validTo})),absences:d.absences.map(a=>({t:a.trainerId,from:a.from,to:a.to,all:a.allDay!=='FALSE'&&a.allDay!==false,a:a.start,b:a.end,type:a.type}))};
 const same=(a,b)=>JSON.stringify(a,Object.keys(flat(a)).sort())===JSON.stringify(b,Object.keys(flat(b)).sort());
 if(!S.d.orari||!same(o,S.d.orari)){S.d.orari=o;turni(o);S.t=null;draw();rpc('con_orari',{p_token:tok,p_data:o}).catch(()=>{})}}catch(e){oa=Date.now()-5e5;if(!S.d.orari)toast('Orari Trainer non raggiungibili: i turni potrebbero mancare')}}
const flat=o=>{const k={};JSON.stringify(o,(a,v)=>{k[a]=1;return v});return k};

/* ---------- turni e orari liberi ---------- */
let TU={};
function turni(o){TU={};for(const p of S.d.persone.map(x=>x.p)){const t=o.trainers.find(t=>t.name===p||p.startsWith(t.name+' '));if(t)TU[p]={s:o.slots.filter(s=>s.t===t.id),x:o.absences.filter(a=>a.t===t.id)}}}
const sede=l=>/pisa/i.test(l)?'Pisa':/cecina|lab/i.test(l)?'Cecina':'';
const nomeL=l=>l==='Cecina Center'?'Cecina':l;
const ass=(p,g)=>(TU[p]?.x||[]).filter(a=>a.from<=g&&a.to>=g);
const tur=(p,g)=>{const w=dow(g);if(ass(p,g).some(a=>a.all))return[];return(TU[p]?.s||[]).filter(s=>s.day===w&&(!s.f||s.f<=g)&&(!s.u||s.u>=g)).map(s=>({a:hm(s.a),b:hm(s.b),l:s.site,s:sede(s.site),t:1})).sort((x,y)=>x.a-y.a)};
const voci=(p,g,k)=>S.d.voci.filter(v=>v.p===p&&(!k||v.k===k)&&(v.g?v.g===g:v.dow===dow(g)));
const busy=(p,g)=>[...tur(p,g),...ass(p,g).map(a=>a.all?{a:0,b:24}:{a:hm(a.a),b:hm(a.b)}),...voci(p,g,'imp').map(v=>({a:+v.a,b:+v.b})),...S.d.cons.filter(c=>c.p===p&&c.g===g&&attiva(c)).map(c=>({a:+c.a,b:+c.a+1,s:c.s}))];
const cop=(p,g,l,t)=>S.d.persone.some(({p:q})=>q!==p&&tur(q,g).some(x=>x.l===l&&x.a<=t&&x.b>=t+1)&&!S.d.cons.some(c=>c.p===q&&c.g===g&&attiva(c)&&t<+c.a+1&&t+1>+c.a));
const stacco=(x,s)=>x.s&&(x.s==='Pisa')!==(s==='Pisa')?C.VIAGGIO:0;
function slots(){if(S.t)return S.t;const o=[],min=piu(oggi(),2);
 for(const q of S.d.persone){if(!q.fa||q.assente)continue;for(const g of giorni()){const V=[...voci(q.p,g,'lm'),...(g>=min&&dow(g)<5&&!festa(g)?voci(q.p,g,'fascia'):[])];if(!V.length)continue;const B=busy(q.p,g);
  for(const v of V)for(let t=+v.a;t+1<=+v.b;){
   if((g===oggi()&&t<=ora())||(v.dur&&!cop(q.p,g,v.dur,t))||B.some(x=>{if(v.dur&&x.t&&x.l===v.dur)return false;const k=stacco(x,v.s);return t<x.b+k&&t+1>x.a-k})){t+=.5;continue}
   if(!o.some(x=>x.p===q.p&&x.g===g&&Math.abs(x.a-t)<1))o.push({p:q.p,g,a:t,s:v.s,lm:v.k==='lm',j:q.jolly,y:v.k!=='lm'&&!q.jolly&&!(q.fino&&q.fino>=g)});t+=1}}}
 for(const x of o)x.h=x.j&&o.some(y=>!y.j&&!y.y&&y.g===x.g&&y.s===x.s&&Math.abs(y.a-x.a)<1);
 return S.t=o.sort((a,b)=>a.g<b.g?-1:a.g>b.g?1:a.a-b.a||a.y-b.y)}
const FQ={'':()=>1,m:a=>a<13,p:a=>a>=13&&a<17,s:a=>a>=17};
const shown=()=>slots().filter(x=>FQ[S.q](x.a)&&(!$('fs').value||x.s===$('fs').value)&&($('ft').value?x.p===$('ft').value:!x.h));
const ST={wait:['wa','In attesa del trainer'],ok:['ok','Accettata'],no:['no','Rifiutata, da riassegnare'],mv:['no','Da spostare, cliente avvisato']};
const stx=c=>c.prima?['wa','Sostituzione, attesa '+PP(c.p)]:ST[c.st];

/* ---------- messaggi cliente ---------- */
const num=t=>{let n=String(t).replace(/[^\d+]/g,'');if(n.startsWith('+'))return n.slice(1);if(n.startsWith('00'))return n.slice(2);return '39'+n};
const wa=(t,m)=>'https://wa.me/'+num(t)+'?text='+encodeURIComponent(m);
const ric=c=>`Ciao ${c.n.split(' ')[0]}! Ti ricordiamo la consulenza di ${day(c.g)} alle ${h(+c.a)}, in ${C.SEDI[c.s]}. Se non riesci a venire, rispondi a questo messaggio. Effestudio Training Center`;
const spo=c=>{const L=slots().filter(x=>!x.y&&!x.j&&!x.lm&&x.p!==c.p&&x.s===c.s).filter((x,i,l)=>l.findIndex(y=>y.g===x.g)===i).slice(0,3).map(x=>day(x.g)+' alle '+h(x.a));return`Ciao ${c.n.split(' ')[0]}! Per un imprevisto dobbiamo spostare la consulenza di ${day(c.g)} alle ${h(+c.a)}. ${L.length?'Possiamo proporti: '+L.join(', ')+'. Quale ti va meglio?':'Quando ti andrebbe bene?'} Effestudio Training Center`};

/* ---------- disegno ---------- */
let tt,ta;function toast(m,l,fn){$('toast').textContent=m;ta=fn;if(l){const b=document.createElement('button');b.textContent=l;b.dataset.ta=1;$('toast').append(b)}const tp=$('dl').open?$('dl'):document.body;if($('toast').parentNode!==tp)tp.append($('toast'));$('toast').hidden=false;clearTimeout(tt);tt=setTimeout(()=>$('toast').hidden=true,l?6500:4500)}
const wide=()=>innerWidth>1099,apri=()=>{const d=$('dl');if(!d.open)wide()?d.show():d.showModal()},titolo=t=>`<h2 tabindex="-1" autofocus style="outline:0">${t}</h2>`;
function draw(){if(!S.d)return;$('login')?.remove();$('app').hidden=false;document.querySelector('nav').hidden=false;
 if(!adm()&&S.v==='ctl')S.v='slot';document.querySelector('nav [data-v=ctl]').hidden=!adm();
 $('who').hidden=false;$('who').innerHTML=av(io())+E(PP(io()));$('lj').hidden=!mio()?.jolly;
 {const w=$('ft').value;$('ft').innerHTML='<option value="">Tutti i trainer</option>'+S.d.persone.filter(x=>x.fa).map(x=>`<option value="${E(x.p)}">${E(PP(x.p))}</option>`).join('');$('ft').value=w;if($('ft').selectedIndex<0)$('ft').value=''}
 const nw=S.d.cons.filter(c=>c.p===io()&&c.st==='wait').length,bi=document.querySelector('nav [data-v=imp]');bi.querySelector('.nb')?.remove();if(nw)bi.insertAdjacentHTML('beforeend',`<span class="nb" aria-label="${nw} da confermare">${nw}</span>`);
 for(const b of document.querySelectorAll('nav button'))b.dataset.v===S.v?b.setAttribute('aria-current','page'):b.removeAttribute('aria-current');
 for(const v of['slot','imp','ctl'])$('v-'+v).hidden=S.v!==v;({slot:dSlot,imp:dImp,ctl:dCtl})[S.v]()}
function dSlot(){const L=shown(),G=giorni(),fs=$('fs').value,ft=$('ft').value,np=Math.ceil(G.length/6);
 if(!S.sd||!G.includes(S.sd))S.sd=(L.find(x=>!x.lm)||L[0])?.g||G[2];S.pg=Math.max(0,Math.min(np-1,S.pg));
 if(!S.pm){S.pg=G.indexOf(S.sd)/6|0}
 const W=G.slice(S.pg*6,S.pg*6+6);if(!W.includes(S.sd))S.sd=(L.find(x=>W.includes(x.g)))?.g||W[0];
 for(const b of document.querySelectorAll('[data-q]'))b.setAttribute('aria-pressed',b.dataset.q===S.q);
 $('pgt').textContent=corto(W[0])+' - '+corto(W.at(-1))+' '+MM[dt(W.at(-1)).getMonth()];document.querySelector('[data-pg="-1"]').disabled=!S.pg;document.querySelector('[data-pg="1"]').disabled=S.pg>=np-1;
 const pl=L.find(x=>!x.y&&!x.j);$('pl').hidden=!pl;if(pl){$('pl').dataset.s=[pl.p,pl.g,pl.a,pl.s].join('|');$('pl').innerHTML=`<span><small>Primo orario libero</small>${corto(pl.g)}, ${h(pl.a)}, ${pl.s}</span>`}
 const dom=S.d.cons.filter(c=>c.g===piu(oggi(),1)&&attiva(c)&&c.wa&&!c.wai);$('wab').hidden=!dom.length;$('wab').innerHTML=dom.length?`<h3>Promemoria WhatsApp per domani</h3>${dom.map(c=>`<div class="row sp"><span>${h(+c.a)} ${E(c.n)}</span><a class="b p" target="_blank" rel="noopener" href="${E(wa(c.tel,ric(c)))}" data-wa="${c.id}">Invia</a></div>`).join('')}`:'';
 const r=S.d.cons.find(c=>c.id===S.re);$('re').hidden=!r;if(r)$('re').innerHTML=`<span class="tag no">Scegli un nuovo orario per ${E(r.n)}</span><button class="b" data-re0>Annulla</button>`;
 const M=W.map(g=>[...L.filter(x=>x.g===g),...S.d.cons.filter(c=>c.g===g&&attiva(c)&&(!fs||c.s===fs)&&(!ft||c.p===ft)).map(c=>({...c,a:+c.a,bk:1}))].sort((a,b)=>a.a-b.a)),min=piu(oggi(),2);
 $('dy').innerHTML=W.map((g,i)=>{const n=M[i].filter(x=>!x.bk).length,ch=g<min||dow(g)===5||festa(g);return`<button data-sd="${g}" class="${n?'':'z'}" aria-pressed="${g===S.sd}" aria-label="${day(g)}, ${n} liberi">${GG[dt(g).getDay()].slice(0,3)}<b>${dt(g).getDate()}</b><i>${n?n+(n===1?'<u> libero</u>':'<u> liberi</u>'):ch?'chiuso':'-'}</i></button>`}).join('');
 $('grid').innerHTML=W.map((g,i)=>{const l=M[i],H=[...new Set(l.map(s=>s.a))],n=l.some(s=>!s.bk),x=g<min||dow(g)===5||festa(g),d=dt(g);
  return`<div class="day ${x?'x ':''}${g===S.sd?'on':''}"><div class="dh">${GG[d.getDay()]}<b>${d.getDate()}</b></div>${x?`<p>${festa(g)?'Festivo.':g<min?'Chiuso: servono 2 giorni.':'Di norma niente consulenze.'}${n?'':' Lo apre solo il trainer.'}</p>`:l.length?'':'<p>Nessun orario libero</p>'}${H.map(t=>`<div class="hr"><b>${h(t)}</b><div>${l.filter(s=>s.a===t).map(s=>s.bk?`<div class="bk">${av(s.p)}<span>Consulenza ${E(s.n)}<small>con ${E(PP(s.p))}, ${s.s}</small></span></div>`:`<button class="s ${s.y?'wa':s.j?'jo':''}" data-s="${E([s.p,s.g,s.a,s.s].join('|'))}">${av(s.p)}<span>${E(PP(s.p))}<small>${s.s}${s.j?', jolly':s.lm?', apertura straordinaria':s.y?', da verificare':''}</small></span></button>`).join('')}</div></div>`).join('')}</div>`}).join('')}
const GS=['lunedì','martedì','mercoledì','giovedì','venerdì','sabato'];
function dImp(){const me=io(),q=mio(),mie=S.d.cons.filter(c=>(c.p===me||c.prima===me));
 const so=$('as').value;$('as').innerHTML=q.sedi.map(x=>`<option>${x}</option>`).join('');if(q.sedi.includes(so))$('as').value=so;
 $('mc').innerHTML='<h3>Le tue consulenze</h3>'+(mie.map(c=>`<div class="it k" style="margin:0;padding:10px 12px"><span><b>${day(c.g)}, ${h(+c.a)}</b><br>${E(c.n)}, ${c.s}<br><small style="color:inherit">${E(c.tel)} · ${E(c.o||'obiettivo non indicato')}</small></span>${c.prima===me?`<span class="tag wa">Attesa ${E(PP(c.p))}</span>`:c.st==='mv'||c.st==='no'?`<button data-ria="${c.id}">Riprenota</button>`:c.st==='wait'?`<button data-open="${c.id}">Rispondi</button>`:`<button data-em="${c.id}">Non posso</button>`}</div>`).join('')||'<p class="m">Nessuna consulenza in programma.</p>')+(mie.length?'<p class="m">Una consulenza accettata resta tua. "Non posso" vale solo per emergenza o malattia.</p>':'');
 const riga=(v,x)=>`<div class="it ${v.k==='imp'?'':'ok'}"><span><b>${h(+v.a)}-${h(+v.b)}</b> ${v.k==='imp'?E(v.n||'Occupato'):v.k==='lm'?'Apertura straordinaria, '+v.s:'Fascia consulenze, '+v.s+(v.dur?', durante il turno':'')}</span><button data-del="${v.id}">Togli</button></div>`,V=S.d.voci.filter(v=>v.p===me),ref=GS.map((_,w)=>{let g=oggi();while(dow(g)!==w)g=piu(g,1);return g});
 $('ag').innerHTML='<h3>La tua settimana tipo</h3><p class="m">In grigio i turni da Orari Trainer, in verde quando sei disponibile.</p>'+GS.map((n,w)=>{const a=[...(TU[me]?.s||[]).filter(s=>s.day===w&&(!s.f||s.f<=piu(oggi(),7))&&(!s.u||s.u>=oggi())).map(s=>({a:hm(s.a),x:`<div class="it"><span><b>${h(hm(s.a))}-${h(hm(s.b))}</b> Turno ${E(nomeL(s.site))}</span></div>`})),...V.filter(v=>v.dow===w).map(v=>({a:+v.a,x:riga(v)}))].sort((x,y)=>x.a-y.a);return`<div class="ag"><div><b>${n.slice(0,3)}</b></div><div>${a.map(z=>z.x).join('')||'<span class="m">Niente inserito</span>'}</div></div>`}).join('')
  +(V.some(v=>v.g)?'<h3>Solo in questi giorni</h3>'+V.filter(v=>v.g).sort((a,b)=>a.g<b.g?-1:1).map(v=>`<div class="ag"><div><b>${corto(v.g)}</b></div><div>${riga(v)}</div></div>`).join(''):'');
 $('cf').hidden=q.jolly;if(!q.jolly){const ok=q.fino&&q.fino>=oggi(),sc=ok&&q.fino<=piu(oggi(),7);
 $('cf').innerHTML=`<h3>Le tue disponibilità</h3>${q.assente?'<p><span class="tag no">Non disponibile</span></p><p class="m">I tuoi orari sono nascosti finché non li riapri.</p>':ok?`<p><span class="tag ${sc?'wa':'ok'}">${sc?'In scadenza':'Confermate'}</span></p><p class="m">Valide fino a ${day(q.fino)}. Le fasce si ripetono da sole: segna solo le eccezioni, almeno 7 giorni prima.</p>`:'<p>È obbligatorio: metti le fasce di una settimana tipo e gli impegni che sai già, poi conferma per 4 settimane. Finché non lo fai, i tuoi orari restano gialli.</p>'}${q.assente?'<button class="b p" data-cf="apri">Riapri le disponibilità</button>':`${ok&&q.fino>piu(oggi(),21)?'':`<button class="b p" data-cf="ok">${ok?'Tutto uguale per altre 4 settimane':'Conferma per 4 settimane'}</button>`}<button class="b" data-cf="no">Per ora non posso</button>`}`}
 dProp(me,q)}
function dProp(me,q){if(q.jolly){$('pr').innerHTML='<h3>I tuoi orari da jolly</h3><p>Li vedi solo tu. In "Orari liberi" ti compaiono quando nessun trainer è libero: decidi tu se fare la consulenza.</p><p class="m">Per aggiungerli scegli "Fascia consulenze" qui sotto.</p>';return}
 const R=[];for(let w=0;w<5;w++){let g=piu(oggi(),2);while(dow(g)!==w||festa(g))g=piu(g,1);const T=(TU[me]?.s||[]).filter(s=>s.day===w&&(!s.f||s.f<=g)&&(!s.u||s.u>=g)).map(s=>({a:hm(s.a),b:hm(s.b),l:s.site,s:sede(s.site)})).sort((a,b)=>a.a-b.a),F=S.d.voci.filter(v=>v.p===me&&v.dow===w),B=[...T,...F.filter(v=>v.k==='imp').map(v=>({a:+v.a,b:+v.b}))];
  for(const t of T){if(!t.s||!q.sedi.includes(t.s))continue;const du=[];for(let z=t.a;z+1<=t.b;z+=.5)if(cop(me,g,t.l,z)){const u=du.at(-1);if(u&&z<=u[1])u[1]=z+1;else du.push([z,z+1,2])}
   const c=[[t.a-1,t.a,0],[t.b,t.b+1,1],...du].filter(([a,b,n])=>a>=7&&b<=21.5&&!F.some(v=>v.k!=='imp'&&a<+v.b&&b>+v.a)&&(n===2||!B.some(x=>{const k=stacco(x,t.s);return a<x.b+k&&b>x.a-k})));if(c.length)R.push({w,t,c})}}
 $('pr').innerHTML='<h3>Proposte dai tuoi turni</h3>'+(R.length?'<p class="m">Sei già in sede in questi orari. Tocca quando puoi fare una consulenza. "Durante" compare solo se c\'è un collega nella stessa sala.</p>'+R.map(({w,t,c})=>`<div><b>Ogni ${GS[w]}, ${E(nomeL(t.l))} ${h(t.a)}-${h(t.b)}</b><div class="pp">${c.map(([a,b,n])=>`<button class="b" data-pr="${E([w,a,b,t.s,n===2?t.l:''].join('|'))}">${['Prima','Dopo','Durante'][n]}<br><span>${h(a)}-${h(b)}</span></button>`).join('')}</div></div>`).join(''):'<p class="m">Nessuna proposta: aggiungi tu le fasce qui sotto.</p>')}
function dCtl(){const g0=oggi(),g1=piu(g0,1),riga=c=>`<div><b class="t">${h(+c.a)}</b> <b>${E(PP(c.p))}</b>, ${c.s}<br><span class="m">${E(c.n)} · ${E(c.tel)} · ${stx(c)[1]}</span></div>`;
 $('od').innerHTML=[['Oggi',g0],['Domani',g1]].map(([t,g])=>`<div class="card"><h3>${t}, ${day(g)}: chi fa la consulenza</h3>${S.d.cons.filter(c=>c.g===g&&attiva(c)).map(riga).join('')||'<p>Nessuna consulenza.</p>'}</div>`).join('');
 const G=giorni().slice(0,12),q=G[S.qd]||G[0],L=slots().filter(x=>x.g===q),bar=(a,b,k,t)=>`<i class="${k}" style="left:${(Math.max(a,7)-7)/15*100}%;width:${(Math.min(b,22)-Math.max(a,7))/15*100}%" title="${E(t)}"></i>`;
 $('qu').innerHTML=`<div class="row sp"><h3>Quadro completo, ${day(q)}</h3><label class="f"><select id="qg" aria-label="Giorno">${G.map((g,i)=>`<option value="${i}" ${i===S.qd?'selected':''}>${day(g)}</option>`).join('')}</select></label></div><div class="row"><span class="k"><i class="i-t"></i>Turno</span><span class="k"><i class="i-f"></i>Libero per consulenze</span><span class="k"><i class="i-m"></i>Impegno</span><span class="k"><i class="i-c"></i>Consulenza</span></div>
 <div><div class="q" style="border:0;padding:0"><span class="ax0"></span><div class="ax">${[8,11,14,17,20].map(t=>`<span style="left:${(t-7)/15*100}%">${t}:00</span>`).join('')}</div></div>${S.d.persone.map(({p,jolly})=>{const T=tur(p,q),A=ass(p,q),f=L.filter(x=>x.p===p),im=voci(p,q,'imp'),co=S.d.cons.filter(c=>c.p===p&&c.g===q&&attiva(c));
  const tx=[...co.map(c=>`<b>Consulenza ${h(+c.a)}: ${E(c.n)}, ${c.s}</b>`),f.length?`Libero ${f.map(x=>h(x.a)).join(', ')} (${[...new Set(f.map(x=>x.s))].join(' e ')})${f[0].y?', da verificare':''}`:'',...im.map(i=>`${E(i.n||'Occupato')} ${h(+i.a)}-${h(+i.b)}`),A.length?'Assente'+(A[0].all?'':' '+A[0].a+'-'+A[0].b):'',T.length?'Turno '+T.map(x=>h(x.a)+'-'+h(x.b)+' '+E(nomeL(x.l))).join(', '):''].filter(Boolean);
  return`<div class="q"><b style="display:flex;gap:6px;align-items:center">${av(p)}${E(PP(p))}${jolly?' <span class="m">jolly</span>':''}</b><div class="tr">${A.map(a=>a.all?bar(7,22,'i-t','Assente'):bar(hm(a.a),hm(a.b),'i-t','Assente')).join('')}${T.map(x=>bar(x.a,x.b,'i-t','Turno')).join('')}${f.map(x=>bar(x.a,x.a+1,'i-f','Libero')).join('')}${im.map(i=>bar(+i.a,+i.b,'i-m','Impegno')).join('')}${co.map(c=>bar(+c.a,+c.a+1,'i-c',c.n)).join('')}</div><p class="m">${tx.join(' · ')||'Niente in programma'}</p></div>`}).join('')}</div>`;
 $('cl').innerHTML='<h3>Consulenze prenotate</h3>'+(S.d.cons.filter(c=>c.g>=g0||!attiva(c)).map(c=>`<div class="ag" style="grid-template-columns:1fr"><div class="row sp"><b>${day(c.g)}, ${h(+c.a)}</b><span class="tag ${stx(c)[0]}">${stx(c)[1]}</span></div><div>${E(c.n)} con ${E(PP(c.p))}, ${c.s}<br><span class="m">${E(c.tel)} · ${E(c.o||'obiettivo non indicato')} · ${E(c.da)}</span></div><div class="row">${attiva(c)?'':`<button class="b p" data-ria="${c.id}">Riassegna</button>`}<button class="b" data-can="${c.id}">Annulla consulenza</button></div></div>`).join('')||'<p>Nessuna consulenza prenotata.</p>');
 const ore=p=>S.d.voci.filter(v=>v.p===p&&v.k==='fascia').reduce((n,v)=>n+ +v.b- +v.a,0);
 $('st').innerHTML='<h3>Ultimi avvisi</h3>'+(S.d.avvisi.map(x=>`<p>${E(x.t)}<br><span class="m">${x.q}</span></p>`).join('')||'<p class="m">Nessuno.</p>')+'<h3>Trainer</h3><p class="m">Vedi chi manca, ma le disponibilità le inserisce solo il trainer.</p>'+S.d.persone.filter(x=>!x.jolly).map(x=>{const o=ore(x.p),ok=x.fino&&x.fino>=g0,t=x.assente?['','Non disponibile']:ok?['ok','Fino al '+dt(x.fino).getDate()+' '+MM[dt(x.fino).getMonth()]]:o?['wa','Non ha confermato']:['no','Non ha messo niente'];return`<div class="ag" style="grid-template-columns:1fr"><div class="row sp"><span><b>${E(PP(x.p))}</b> <span class="m">${x.sedi.join(' e ')}</span></span><span class="tag ${t[0]}">${t[1]}</span></div><span class="m">${o?String(o).replace('.',',')+' ore di disponibilità a settimana':'Nessuna disponibilità inserita'}</span><label class="c"><input type="checkbox" data-fa="${E(x.p)}" ${x.fa?'checked':''}>Fa consulenze</label></div>`}).join('')}

/* ---------- finestre ---------- */
function book(k){const[p,g,a,s]=k.split('|'),r=$('bk')&&$('dl').open?{n:$('bn').value,tel:$('bt').value,o:$('bo').value,da:document.querySelector('[name=bd]:checked').value,wa:$('bw').checked}:S.d.cons.find(c=>c.id===S.re)||{},x=slots().find(x=>x.p===p&&x.g===g&&x.a==a);
 $('db').innerHTML=`<form id="bk" data-k="${E(k)}">${titolo(day(g)+', '+h(+a))}<p>Con ${E(PP(p))}, sede di ${s}<br><span class="m">${C.SEDI[s]}</span></p>${x?.y?`<p class="msg" style="background:var(--was);color:var(--wa)">${E(PP(p))} non ha confermato le disponibilità: sentilo prima di dare l'orario al cliente.</p>`:x?.j?'<p class="msg">Nessun trainer è libero a quell\'ora. Questo orario lo vedi solo tu: prenota se la fai tu.</p>':''}
 <label>Nome e cognome<input id="bn" required minlength="2" maxlength="80" autocomplete="off" autocapitalize="words" enterkeyhint="next" value="${E(r.n||'')}"></label><label>Telefono<input id="bt" type="tel" inputmode="tel" required minlength="5" maxlength="30" autocomplete="off" value="${E(r.tel||'')}"></label><label>Obiettivo, facoltativo<input id="bo" maxlength="200" autocomplete="off" value="${E(r.o||'')}" placeholder="Dimagrimento, forza, rientro da stop"></label>
 <fieldset class="pv"><legend>Da dove arriva</legend><div>${['Chiamata','Di persona','WhatsApp','Modulo sito'].map(v=>`<label><input type="radio" name="bd" value="${v}" ${(r.da||'Chiamata')===v?'checked':''}><span>${v}</span></label>`).join('')}</div></fieldset><label class="c"><input type="checkbox" id="bw" ${r.wa===false?'':'checked'}>Il cliente vuole il promemoria su WhatsApp</label><div class="row"><button class="b p">Prenota</button><button type="button" class="b" data-x>Chiudi</button></div></form>`;apri();if(wide())$('bn').focus()}
function rispondi(id){const c=S.d.cons.find(x=>x.id==id);if(!c)return;$('db').innerHTML=`<div class="o">${titolo('Nuova consulenza')}<div class="msg"><b>${E(c.n)}</b>\n${day(c.g)}, ${h(+c.a)}-${h(+c.a+1)}\n${C.SEDI[c.s]}\nTel. ${E(c.tel)}\n${E(c.o||'Obiettivo non indicato')}</div>${c.prima?`<p>${E(PP(c.prima))} ti chiede di sostituirlo.</p>`:''}<p class="m">Se accetti, la consulenza resta tua.</p><div class="row"><button class="b p" data-ans="accetta|${c.id}">Accetta</button><button class="b" data-ans="rifiuta|${c.id}">Rifiuta</button></div><button class="b" data-x>Più tardi</button></div>`;apri()}
function emerg(id){const c=S.d.cons.find(x=>x.id==id),L=slots().filter(x=>x.g===c.g&&x.a===+c.a&&x.s===c.s&&x.p!==c.p&&!x.j),m=spo(c);
 const lib=S.d.persone.filter(q=>!q.jolly&&q.p!==c.p&&q.fa&&!q.assente&&q.sedi.includes(c.s)&&!L.some(x=>x.p===q.p)&&!busy(q.p,c.g).some(x=>{const k=stacco(x,c.s);return +c.a<x.b+k&&+c.a+1>x.a-k}));
 $('db').innerHTML=`<div class="o">${titolo('Non puoi fare la consulenza')}<p>${E(c.n)}, ${day(c.g)} alle ${h(+c.a)}, ${c.s}</p><fieldset class="pv"><legend>Motivo</legend><div>${['Emergenza','Malattia'].map((x,i)=>`<label><input type="radio" name="mo" value="${x}" ${i?'':'checked'}><span>${x}</span></label>`).join('')}</div></fieldset><h3>1. Cerca un sostituto</h3><p class="m">Finché non accetta, la consulenza resta tua.</p>${[...L.map(x=>[x.p,x.y?'da verificare':'disponibile',x.y]),...lib.map(q=>[q.p,'non ha dato disponibilità, ma non risulta occupato',1])].map(([p,t,y])=>`<button class="s ${y?'wa':''}" data-sub="${E(c.id+'|'+p)}">${av(p)}<span>Chiedi a ${E(PP(p))}<small>${t}</small></span></button>`).join('')||'<p>Nessuno risulta libero a quell\'ora. Prova a sentire i colleghi, poi passa al punto 2.</p>'}
 <h3>2. Se non lo trovi, scrivi tu al cliente</h3><p class="m">Dal telefono aziendale o dal tuo. Numero: ${E(c.tel)}</p><div class="msg wh">${E(m)}</div><a class="b" target="_blank" rel="noopener" href="${E(wa(c.tel,m))}">Apri WhatsApp col messaggio</a><button class="b p" data-scr="${c.id}">Ho scritto: segna da spostare</button><button class="b" data-x>Indietro</button></div>`;apri();$('dl').scrollTop=0}
const chiedi=(t,p,b,fn)=>{$('db').innerHTML=`<div class="o">${titolo(t)}<p>${p}</p><div class="row"><button class="b p" id="si">${b}</button><button class="b" data-x>Indietro</button></div></div>`;apri();$('si').onclick=fn};
function login(m){S.d=null;S.raw=null;ls.set('con-data',null);$('app').hidden=true;document.querySelector('nav').hidden=true;$('who').hidden=true;if($('dl').open)$('dl').close();$('login')?.remove();const me=ls.get('pul-me')||'';
 document.querySelector('header.top').insertAdjacentHTML('afterend',`<form id="login"><h2>Entra</h2><p class="m">Stesso nome e PIN di Check Pulizie.</p><label>Chi sei<select id="ln">${["Andrea D'Amore",'Luca Fierabracci','Leonardo Masoni','Alessandro de Cunzolo','Simone Causarano','Davide Piccinini','Ismael Sakho','Giovanni Zaccheo','Erika Bartolini','Francesco Moretti','Giuseppe Mauceli'].map(p=>`<option ${p===me?'selected':''}>${E(p)}</option>`).join('')}</select></label><label>PIN<input id="lp" type="password" inputmode="numeric" autocomplete="current-password" required></label><div class="err" id="le" role="alert" ${m?'':'hidden'}>${E(m||'')}</div><button class="b p">Entra</button><p class="m">PIN dimenticato? Chiedi ad Andrea.</p></form>`)}

/* ---------- modulo impegni ---------- */
function kind(){const k=$('ak').value,w=$('ar').value==='1'&&k!=='lm',o=$('ad').value;$('lt').hidden=k!=='imp';$('ls').hidden=k==='imp';$('ar').disabled=k==='lm';if(k==='lm')$('ar').value='0';
 $('ad').innerHTML=w?GS.slice(0,k==='fascia'?5:6).map((n,i)=>`<option value="${i}">${n}</option>`).join(''):giorni().filter((g,i)=>k==='lm'?g<=piu(oggi(),1)||dow(g)===5:k==='fascia'?dow(g)<5&&g>=piu(oggi(),2):1).map(g=>`<option value="${g}">${day(g)}</option>`).join('');if([...$('ad').options].some(x=>x.value===o))$('ad').value=o;$('ae').hidden=true}
function pre(){$('ak').value='imp';$('ar').value='1';$('aa').value='9';$('ab').value='10';$('at').value='';kind()}
const go=v=>{S.v=v;draw();scrollTo(0,0)};
document.addEventListener('click',async e=>{const l=e.target.closest('a[data-wa]');if(l){const c=S.d.cons.find(x=>x.id==l.dataset.wa);c.wai=true;setTimeout(draw,300);rpc('con_azione',{p_token:tok,p_id:c.id,p_cosa:'wa'}).catch(()=>{});return}
 const b=e.target.closest('button');if(!b)return;const q=b.dataset,mo=()=>document.querySelector('[name=mo]:checked').value;
 if(q.ta){$('toast').hidden=true;ta?.()}
 else if(q.v){if($('dl').open)$('dl').close();go(q.v)}
 else if('q'in q){S.q=q.q;S.pm=0;S.sd=null;draw()}
 else if(q.pg){S.pg+=+q.pg;S.pm=1;draw()}
 else if(q.sd){S.sd=q.sd;S.pm=1;draw();$('dy').querySelector('[aria-pressed=true]').focus({preventScroll:true})}
 else if(b.id==='toadd')$('add').scrollIntoView({block:'start',behavior:'smooth'});
 else if(b.id==='who')chiedi(E(io()),'Vuoi uscire da questo dispositivo? Uscirai anche da Check Pulizie.','Esci',()=>{tok='';ls.set('pul-tok',null);login()});
 else if(q.s){book(q.s);document.querySelectorAll('.s').forEach(x=>x.classList.toggle('sel',x.dataset.s===q.s))}
 else if('x'in q)$('dl').close();
 else if(q.open)rispondi(q.open);
 else if(q.ans){const[a,id]=q.ans.split('|');if(await fa('con_azione',{p_id:+id,p_cosa:a},a==='accetta'?'Accettata: è nella tua agenda':'Rifiutata: Andrea riceve un avviso'))$('dl').close()}
 else if(q.del){const v=S.d.voci.find(x=>x.id==q.del);await fa('con_voce_del',{p_id:v.id},'Tolta','Annulla',()=>fa('con_voce',{v:{k:v.k,dow:v.dow??'',g:v.g||'',a:v.a,b:v.b,s:v.s,dur:v.dur||'',n:v.n}},'Ripristinata'))}
 else if(q.cf){if(q.cf==='no')chiedi('Per ora non posso','I tuoi orari spariscono dal calendario finché non li riapri. Le consulenze già prese restano tue.','Conferma',async()=>{if(await fa('con_conferma',{p_cosa:'no'},'Segnato'))$('dl').close()});else await fa('con_conferma',{p_cosa:q.cf},q.cf==='ok'?'Fatto: i tuoi orari sono verdi':'Riaperte: ora conferma')}
 else if(q.pr){const[w,a,z,s,dur]=q.pr.split('|');await fa('con_voce',{v:{k:'fascia',dow:w,a,b:z,s,dur}},'Aggiunta, si ripete ogni settimana')}
 else if(q.em)emerg(q.em);
 else if(q.sub){const[id,p]=q.sub.split('|');if(await fa('con_azione',{p_id:+id,p_cosa:'sostituto',p_x:{p,motivo:mo()}},`Chiesto a ${PP(p)}: resta tua finché non accetta`))$('dl').close()}
 else if(q.scr){if(await fa('con_azione',{p_id:+q.scr,p_cosa:'sposta',p_x:{motivo:mo()}},'Segnata. Quando il cliente risponde, premi Riprenota'))$('dl').close()}
 else if(q.can){const c=S.d.cons.find(x=>x.id==q.can);chiedi('Annulla consulenza',`${E(c.n)}, ${day(c.g)} alle ${h(+c.a)} con ${E(PP(c.p))}. Sparisce anche da Google Calendar e ${E(PP(c.p))} riceve la mail. Il cliente va avvisato da voi.`,'Annulla consulenza',async()=>{if(await fa('con_azione',{p_id:c.id,p_cosa:'annulla'},'Consulenza annullata'))$('dl').close()})}
 else if(q.ria){S.re=+q.ria;S.sd=null;S.pm=0;go('slot')}
 else if('re0'in q){S.re=null;draw()}
 else if(b.id==='copy'){const L=shown().filter(x=>!x.y&&!x.j&&!x.lm),G=[...new Set(L.map(x=>x.g))].slice(0,5);if(!L.length)return toast('Nessun orario verde da copiare');
  const m=G.map(g=>'• '+day(g)+': '+['Cecina','Pisa'].map(s=>{const t=[...new Set(L.filter(x=>x.g===g&&x.s===s).map(x=>h(x.a)))];return t.length?t.join(', ')+' ('+s+')':''}).filter(Boolean).join(' · ')).join('\n'),t='Ciao! Per la consulenza abbiamo questi orari:\n'+m+'\nQuale ti va meglio?';
  $('db').innerHTML=`<div class="o">${titolo('Testo da incollare')}<div class="msg wh">${E(t)}</div><p class="m">I primi 5 giorni con orari verdi, secondo i filtri scelti.</p><button class="b" data-x>Chiudi</button></div>`;apri();navigator.clipboard?.writeText(t).then(()=>toast('Copiato'),()=>toast('Tieni premuto sul testo e copialo'))}});
$('dl').addEventListener('close',()=>{document.querySelectorAll('.s.sel').forEach(x=>x.classList.remove('sel'));$('db').innerHTML=''});
$('dl').addEventListener('click',e=>{if(e.target===$('dl')&&!$('bk'))$('dl').close()});
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&$('dl').open)$('dl').close()});
document.addEventListener('change',async e=>{const t=e.target;if(t.id==='fs'||t.id==='ft'){S.sd=null;S.pm=0;draw()}else if(t.id==='ak'||t.id==='ar')kind();else if(t.id==='qg'){S.qd=+t.value;draw()}else if(t.dataset.fa)await fa('con_fa',{p_person:t.dataset.fa,p_fa:t.checked},'Salvato')});
document.addEventListener('submit',async e=>{e.preventDefault();
 if(e.target.id==='login'){const b=e.target.querySelector('button');b.disabled=true;try{const n=$('ln').value;tok=await rpc('pul_login',{p_person:n,p_pin:$('lp').value.trim()});ls.set('pul-tok',tok);ls.set('pul-me',n);await load()}catch(x){if($('le')){$('le').textContent=x.message;$('le').hidden=false}b.disabled=false}}
 if(e.target.id==='bk'){const[p,g,a,s]=e.target.dataset.k.split('|'),n=$('bn').value.trim(),re=S.re,id=await fa('con_prenota',{c:{id:re||'',p,g,a:+a,s,n,tel:$('bt').value.trim(),o:$('bo').value,da:document.querySelector('[name=bd]:checked').value,wa:$('bw').checked}});
  if(id){S.re=null;S.sd=g;S.pm=0;$('dl').close();draw();toast(p===io()?`Prenotata: ${n}, ${corto(g)} alle ${h(+a)}`:`Prenotata: ${n}, ${corto(g)} alle ${h(+a)}. ${PP(p)} riceve la mail`)}else{S.t=null;draw()}}
 if(e.target.id==='add'){const k=$('ak').value,w=$('ar').value==='1'&&k!=='lm',a=+$('aa').value,b=+$('ab').value,er=m=>{$('ae').textContent=m;$('ae').hidden=false};if(b<=a)return er("L'ora di fine deve venire dopo quella di inizio.");if(k!=='imp'&&b-a<1)return er('Una consulenza dura 1 ora: allunga la fascia.');
  if(S.busy)return;S.busy=true;try{await rpc('con_voce',{p_token:tok,v:{k,dow:w?$('ad').value:'',g:w?'':$('ad').value,a,b,s:k==='imp'?'':$('as').value,n:k==='imp'?$('at').value:''}});await load();pre();toast(k==='imp'?'Salvato: in quell\'orario non sei prenotabile':'Salvato','Vedi orari liberi',()=>go('slot'))}catch(x){er(x.message)}finally{S.busy=false}}});
/* ---------- avvio: prima i dati salvati, poi quelli freschi ---------- */
let q='';for(let t=7;t<=21.5;t+=.5)q+=`<option value="${t}">${h(t)}</option>`;$('aa').innerHTML=$('ab').innerHTML=q;pre();
if(!tok)login();else{const c=ls.get('con-data');if(c)try{S.raw=c;usa(JSON.parse(c))}catch(e){S.raw=null}load().catch(e=>{if(tok)toast(e.message)})}
const agg=()=>{if(tok&&S.d&&!S.busy&&!document.hidden)load().catch(()=>{})};setInterval(agg,45000);document.addEventListener('visibilitychange',agg);addEventListener('online',agg);
}
