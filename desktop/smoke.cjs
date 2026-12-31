const {app}=require('electron');
app.on('browser-window-created',(_,w)=>{
 w.webContents.on('console-message',(_,level,msg)=>console.log(msg));
 setTimeout(async()=>{require('fs').writeFileSync('/tmp/rrjshot.png',(await w.capturePage()).toPNG());app.quit()},4200);
});
require('./main.cjs');
