const {app,BrowserWindow,protocol,net}=require('electron');
const path=require('node:path'),{pathToFileURL}=require('node:url');
protocol.registerSchemesAsPrivileged([{scheme:'rrj',privileges:{standard:true,secure:true,supportFetchAPI:true,corsEnabled:true}}]);
app.setName('RRJ Showroom');
app.whenReady().then(()=>{
 const root=path.join(__dirname,'web');
 protocol.handle('rrj',request=>{
 const u=new URL(request.url);
 const file=path.resolve(root,'.'+decodeURIComponent(u.pathname));
 if(u.host!=='shop'||!file.startsWith(root+path.sep))return new Response('',{status:403});
 return net.fetch(pathToFileURL(file).href);
 });
 const win=new BrowserWindow({width:442,height:850,minWidth:340,minHeight:580,title:'RRJ Showroom',webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
 win.webContents.setWindowOpenHandler(()=>({action:'deny'}));
 win.webContents.on('will-navigate',e=>e.preventDefault());
 win.loadURL('rrj://shop/index.html');
});
app.on('window-all-closed',()=>app.quit());
