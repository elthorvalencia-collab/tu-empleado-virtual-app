/* QR propio sin internet — Tu Empleado Virtual © 2026 Héctor Valencia.
   Codificador QR modo byte, corrección M, versiones 1-10. Sin librerías externas:
   funciona sin conexión y dentro del APK. */
(function(){
"use strict";
var EXP=new Array(512),LOG=new Array(256),x=1;
for(var i=0;i<255;i++){EXP[i]=x;LOG[x]=i;x<<=1;if(x&256)x^=285;}
for(i=255;i<512;i++)EXP[i]=EXP[i-255];
function gmul(a,b){return a&&b?EXP[LOG[a]+LOG[b]]:0;}
function rsGen(n){var p=[1];for(var i=0;i<n;i++){var q=[0];for(var j=0;j<p.length;j++){q[j]^=gmul(p[j],EXP[i]);q[j+1]=(q[j+1]||0)^p[j];}p=q;}return p;}
function rsEC(data,n){var gen=rsGen(n),res=new Array(n).fill(0);
 for(var i=0;i<data.length;i++){var f=data[i]^res.shift();res.push(0);
  for(var j=0;j<n;j++)res[j]^=gmul(gen[j],f);}return res;}
/* [ecPorBloque, [[bloques,datosPorBloque],...]] nivel M */
var TABLA=[null,
 [10,[[1,16]]],[16,[[1,28]]],[26,[[1,44]]],[18,[[2,32]]],[24,[[2,43]]],
 [16,[[4,27]]],[18,[[4,31]]],[22,[[2,38],[2,39]]],[22,[[3,36],[2,37]]],[26,[[4,43],[1,44]]]];
var ALINEA=[[],[],[6,18],[6,22],[6,26],[6,30],[6,34],[6,22,38],[6,24,42],[6,26,46],[6,28,50]];
var RESTO=[0,0,7,7,7,7,7,0,0,0,0];
function capacidad(v){return TABLA[v][1].reduce(function(s,b){return s+b[0]*b[1];},0);}
function bytesUTF8(t){return Array.from(new TextEncoder().encode(t));}
function elegirVersion(nbytes){for(var v=1;v<=10;v++){var cab=v<10?2:3;if(nbytes+cab<=capacidad(v))return v;}return 0;}
function datosFinales(texto,v){
 var bytes=bytesUTF8(texto),bits=[];
 function pon(val,n){for(var i=n-1;i>=0;i--)bits.push((val>>i)&1);}
 pon(4,4);pon(bytes.length,v<10?8:16);
 bytes.forEach(function(b){pon(b,8);});
 var cap=capacidad(v)*8;
 for(var i=0;i<4&&bits.length<cap;i++)bits.push(0);
 while(bits.length%8)bits.push(0);
 var cw=[];for(i=0;i<bits.length;i+=8){var b=0;for(var j=0;j<8;j++)b=(b<<1)|bits[i+j];cw.push(b);}
 var pad=[236,17],k=0;while(cw.length<capacidad(v))cw.push(pad[k++%2]);
 var bloques=[],pos=0,ec=TABLA[v][0];
 TABLA[v][1].forEach(function(g){for(var n=0;n<g[0];n++){var d=cw.slice(pos,pos+g[1]);pos+=g[1];bloques.push({d:d,e:rsEC(d,ec)});}});
 var out=[],maxD=Math.max.apply(null,bloques.map(function(b){return b.d.length;}));
 for(i=0;i<maxD;i++)bloques.forEach(function(b){if(i<b.d.length)out.push(b.d[i]);});
 for(i=0;i<ec;i++)bloques.forEach(function(b){out.push(b.e[i]);});
 return out;
}
function matriz(texto){
 var bytes=bytesUTF8(texto),v=elegirVersion(bytes.length);
 if(!v)return null;
 var n=v*4+17,m=[],reserva=[];
 for(var i=0;i<n;i++){m.push(new Array(n).fill(null));reserva.push(new Array(n).fill(false));}
 function pon(r,c,val){if(r>=0&&r<n&&c>=0&&c<n){m[r][c]=val;reserva[r][c]=true;}}
 function buscador(r0,c0){for(var r=-1;r<8;r++)for(var c=-1;c<8;c++){
   var oscuro=(r>=0&&r<7&&(c===0||c===6))||(c>=0&&c<7&&(r===0||r===6))||(r>=2&&r<5&&c>=2&&c<5);
   pon(r0+r,c0+c,oscuro?1:0);}}
 buscador(0,0);buscador(0,n-7);buscador(n-7,0);
 for(i=8;i<n-8;i++){pon(6,i,i%2?0:1);pon(i,6,i%2?0:1);}
 var al=ALINEA[v];
 al.forEach(function(r){al.forEach(function(c){
   if(reserva[r][c])return;
   for(var dr=-2;dr<3;dr++)for(var dc=-2;dc<3;dc++)
     pon(r+dr,c+dc,(Math.max(Math.abs(dr),Math.abs(dc))!==1)?1:0);});});
 /* reserva formato */
 for(i=0;i<9;i++){if(m[8][i]===null)pon(8,i,0);if(m[i][8]===null)pon(i,8,0);}
 for(i=0;i<8;i++){pon(8,n-1-i,0);pon(n-1-i,8,0);}
 pon(n-8,8,1);
 if(v>=7){for(i=0;i<6;i++)for(var j=0;j<3;j++){pon(i,n-11+j,0);pon(n-11+j,i,0);}}
 var datos=datosFinales(texto,v),bits=[];
 datos.forEach(function(b){for(var k=7;k>=0;k--)bits.push((b>>k)&1);});
 for(i=0;i<RESTO[v];i++)bits.push(0);
 var mejor=null,mejorPena=1e18;
 for(var mascara=0;mascara<8;mascara++){
   var mm=m.map(function(f){return f.slice();}),idx=0,sube=true;
   for(var col=n-1;col>0;col-=2){if(col===6)col--;
     for(var t=0;t<n;t++){var r=sube?n-1-t:t;
       for(var dc=0;dc<2;dc++){var c=col-dc;
         if(reserva[r][c])continue;
         var bit=idx<bits.length?bits[idx++]:0;
         var inv=false;
         switch(mascara){
           case 0:inv=(r+c)%2===0;break;case 1:inv=r%2===0;break;
           case 2:inv=c%3===0;break;case 3:inv=(r+c)%3===0;break;
           case 4:inv=(Math.floor(r/2)+Math.floor(c/3))%2===0;break;
           case 5:inv=(r*c)%2+(r*c)%3===0;break;
           case 6:inv=((r*c)%2+(r*c)%3)%2===0;break;
           case 7:inv=((r+c)%2+(r*c)%3)%2===0;break;}
         mm[r][c]=inv?bit^1:bit;}}
     sube=!sube;}
   /* formato: nivel M = 00 */
   var fd=mascara,d=fd<<10;
   for(var k=14;k>=10;k--)if(d&(1<<k))d^=0x537<<(k-10);
   var fmt=((fd<<10)|d)^0x5412;
   var fbit=function(k){return (fmt>>k)&1;};
   for(i=0;i<6;i++)mm[8][i]=fbit(i);
   mm[8][7]=fbit(6);mm[8][8]=fbit(7);mm[7][8]=fbit(8);
   for(i=9;i<15;i++)mm[14-i][8]=fbit(i);
   for(i=0;i<8;i++)mm[n-1-i][8]=fbit(i);
   for(i=8;i<15;i++)mm[8][n-15+i]=fbit(i);
   mm[n-8][8]=1;
   if(v>=7){var vd=v<<12;for(k=17;k>=12;k--)if(vd&(1<<k))vd^=0x1F25<<(k-12);
     var vinfo=(v<<12)|vd;
     for(i=0;i<18;i++){var b2=(vinfo>>i)&1;mm[Math.floor(i/3)][n-11+(i%3)]=b2;mm[n-11+(i%3)][Math.floor(i/3)]=b2;}}
   var pena=0,oscuros=0;
   for(var r2=0;r2<n;r2++){var corrida=1;
     for(var c2=1;c2<=n;c2++){if(c2<n&&mm[r2][c2]===mm[r2][c2-1])corrida++;
       else{if(corrida>=5)pena+=3+(corrida-5);corrida=1;}}
     for(c2=0;c2<n;c2++)if(mm[r2][c2])oscuros++;}
   for(var c3=0;c3<n;c3++){var cor2=1;
     for(var r3=1;r3<=n;r3++){if(r3<n&&mm[r3][c3]===mm[r3-1][c3])cor2++;
       else{if(cor2>=5)pena+=3+(cor2-5);cor2=1;}}}
   for(r2=0;r2<n-1;r2++)for(c2=0;c2<n-1;c2++)
     if(mm[r2][c2]===mm[r2][c2+1]&&mm[r2][c2]===mm[r2+1][c2]&&mm[r2][c2]===mm[r2+1][c2+1])pena+=3;
   var patron=[1,0,1,1,1,0,1,0,0,0,0],patron2=[0,0,0,0,1,0,1,1,1,0,1];
   function buscaPatron(linea){var s=0;for(var i2=0;i2+11<=linea.length;i2++){
     var ok1=true,ok2=true;for(var j2=0;j2<11;j2++){if(linea[i2+j2]!==patron[j2])ok1=false;if(linea[i2+j2]!==patron2[j2])ok2=false;}
     if(ok1||ok2)s+=40;}return s;}
   for(r2=0;r2<n;r2++)pena+=buscaPatron(mm[r2]);
   for(c3=0;c3<n;c3++)pena+=buscaPatron(mm.map(function(f){return f[c3];}));
   pena+=Math.floor(Math.abs(oscuros*100/(n*n)-50)/5)*10;
   if(pena<mejorPena){mejorPena=pena;mejor=mm;}
 }
 return mejor;
}
function pintarQR(caja,texto,tam){
 try{
  var m=matriz(String(texto||""));if(!m)return false;
  var n=m.length,borde=2,total=n+borde*2;
  var cv=document.createElement("canvas");cv.width=tam||240;cv.height=tam||240;
  cv.setAttribute("role","img");cv.setAttribute("aria-label","Código QR: "+texto);
  var ctx=cv.getContext("2d"),celda=cv.width/total;
  ctx.fillStyle="#ffffff";ctx.fillRect(0,0,cv.width,cv.height);
  ctx.fillStyle="#000000";
  for(var r=0;r<n;r++)for(var c=0;c<n;c++)
    if(m[r][c])ctx.fillRect(Math.floor((c+borde)*celda),Math.floor((r+borde)*celda),Math.ceil(celda),Math.ceil(celda));
  caja.innerHTML="";caja.appendChild(cv);return true;
 }catch(e){return false;}
}
window.pintarQR=pintarQR;
window.qrMatriz=matriz;
})();
