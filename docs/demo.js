const presets = document.querySelectorAll('.demoChoices button')
const panes = document.querySelectorAll('.pane')
const slider = document.querySelector('#split')
let layout = 'stack'
function position() {
  const x = Number(slider.value)
  document.querySelector(".canvas").dataset.layout=layout
  const half = (100-x)/2
  const rects = {
    stack:[[0,0,x,100],[x,0,100-x,50],[x,50,100-x,50]],
    columns:[[0,0,x,100],[x,0,half,100],[x+half,0,half,100]],
    quarters:[[0,0,x,50],[x,0,100-x,50],[x,50,100-x,50],[0,50,x,50]]
  }[layout]
  panes.forEach((pane,i)=>{
    const r=rects[i]
    pane.style.opacity=r?1:0
    pane.setAttribute('aria-hidden',String(!r))
    if(r) Object.assign(pane.style,{left:r[0]+'%',top:r[1]+'%',width:(r[2]-1)+'%',height:(r[3]-1.6)+'%'})
  })
  document.querySelector('#amount').value=x+'%'
}
slider.addEventListener('input',position)
function applyPreset(btn){
  layout=btn.dataset.mode
  slider.max=layout==='columns'?52:75
  slider.min=layout==='columns'?25:30
  slider.value={stack:60,columns:33,quarters:50}[layout]
  presets.forEach(item=>item.setAttribute('aria-pressed',String(btn===item)))
  position()
}
for(const btn of presets)btn.addEventListener('click',()=>applyPreset(btn))
applyPreset(presets[0])
const views={
  shift:["OpenTile Shift editor with draggable blue dividers","Choose quarters, rows, columns, sixths or an asymmetric split. Drag the blue handles to fine-tune each region."],
  edges:["Editor with eight screen edge controls","Assign each screen edge a layout, a custom zone, or no action. Set how close you need to drag before the preview appears."],
  composer:["OpenTile Composer with a three-app layout","Give two to six apps a home. Save the arrangement, then apply it again with the option to launch missing apps."]
}
const tabs=document.querySelectorAll('.tabs button')
for(const btn of tabs)btn.addEventListener('click',()=>{
  const name=btn.dataset.shot
  const shot=document.querySelector('#shot')
  shot.src=name+'.png'
  shot.alt=views[name][0]
  document.querySelector('#detail').textContent=views[name][1]
  tabs.forEach(item=>item.setAttribute('aria-pressed',String(item===btn)))
})
