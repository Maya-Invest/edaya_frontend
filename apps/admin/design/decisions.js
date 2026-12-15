// Self-contained examples. No calls to production services.
function approvedExamples(){
  const scroll=$('feedScroll'),list=$('examplesList'),retry=$('feedRetry')
  const count=$('numberLoaded'),state=$('feedState'),fail=$('failBatch')
  const total=27
  let loaded=0,pending=null,failed=false
  function updateCount(){
    count.textContent=loaded+($('feedTotal').checked?' of '+total:'')+' loaded'
  }
  function append(){
    if(pending!==null||failed||loaded>=total)return
    const shouldFail=fail.checked
    fail.checked=false
    state.textContent='Loading more…'
    list.setAttribute('aria-busy','true')
    pending=setTimeout(()=>{
      pending=null
      list.removeAttribute('aria-busy')
      if(shouldFail){
        failed=true
        state.textContent='Couldn’t load more records.'
        retry.hidden=false
        return
      }
      addRows()
      checkEnd()
    },550)
  }
  function addRows(){
    const end=Math.min(loaded+8,total)
    const topics=['Invitation','Family meeting','Account access','Attendance report']
    while(loaded<end){
      const id=loaded+1
      const item=document.createElement('li')
      const status=id%5===0?tag('danger','Failed'):id%3===0?tag('warning','Pending'):tag('success','Delivered')
      item.innerHTML='<span class="id">NTF-'+(2040+id)+'</span><span>'+topics[loaded%4]+'</span>'+status
      list.append(item)
      loaded++
    }
    updateCount()
    state.textContent=loaded===total?'End of results':''
    fail.disabled=loaded===total
  }
  function checkEnd(){
    if(scroll.clientHeight && scroll.scrollHeight-scroll.scrollTop-scroll.clientHeight<=68)append()
  }
  function restart(){
    clearTimeout(pending)
    pending=null
    loaded=0
    failed=false
    fail.checked=false
    retry.hidden=true
    scroll.scrollTop=0
    list.replaceChildren()
    list.removeAttribute('aria-busy')
    addRows()
    checkEnd()
  }
  scroll.addEventListener('scroll',checkEnd,{passive:true})
  $('feedTotal').onchange=updateCount
  $('restartFeed').onclick=restart
  retry.onclick=()=>{
    failed=false
    scroll.focus({preventScroll:true})
    retry.hidden=true
    append()
  }
  restart()
  new ResizeObserver(checkEnd).observe(scroll)

  const group=$('prefGroup')
  function groupLayout(){
    if(!group.clientWidth)return
    group.classList.remove('stacked')
    group.classList.add('measuring')
    const stacked=Array.from(group.children).some(pair=>
      pair.children[0].getBoundingClientRect().width+16+pair.children[1].getBoundingClientRect().width>group.clientWidth)
    group.classList.remove('measuring')
    group.classList.toggle('stacked',stacked)
    $('preferenceMode').textContent=stacked?'Stacked group':'Inline group'
  }
  function choice(){
    $('preferenceChoice').textContent=$('longValue').checked?'Only when delivery fails after the last retry or an operator needs to take action':'Always'
    groupLayout()
  }
  $('longValue').onchange=choice
  choice()

  const root=$('decisionSections')
  const tabs=root.querySelector('.destinations'),stack=root.querySelector('.stackTitles')
  const labels=['Notifications','Background work','Accounts · platform-wide']
  const panels=Array.from(root.querySelectorAll('.sectionBody'))
  const probe=tabs.cloneNode(false)
  probe.classList.add('measure')
  probe.setAttribute('aria-hidden','true')
  probe.inert=true
  root.append(probe)
  const buttons=labels.map((title,i)=>{
    const b=document.createElement('button')
    b.textContent=title
    probe.append(b.cloneNode(true))
    b.id='selection-'+i
    b.setAttribute('aria-controls',panels[i].id)
    panels[i].setAttribute('aria-labelledby',b.id)
    b.onclick=()=>{
      if(active!==i)location.hash='decisions/'+panels[i].id.slice(5)
    }
    b.onkeydown=e=>{
      if(compact)return
      const index={ArrowRight:(i+1)%labels.length,ArrowLeft:(i+labels.length-1)%labels.length,Home:0,End:labels.length-1}[e.key]
      if(index===undefined)return
      e.preventDefault()
      buttons[index].focus()
      buttons[index].click()
    }
    return b
  })
  const headings=labels.map(()=>document.createElement('h4'))
  let compact,active=0
  function sections(){
    if(!root.clientWidth)return
    const narrow=probe.getBoundingClientRect().width>root.clientWidth
    const focused=document.activeElement
    const modeChanged=compact!==narrow
    if(modeChanged){
      compact=narrow
      tabs.hidden=compact
      stack.hidden=!compact
      buttons.forEach((button,i)=>{
        if(compact){
          headings[i].append(button)
          stack.append(headings[i],panels[i])
        }else{
          tabs.append(button)
          stack.before(panels[i])
        }
      })
      $('sectionMode').textContent=compact?'Accordion · one section open':'Tabs · one row'
    }
    const selected=panels.findIndex(p=>location.hash==='#decisions/'+p.id.slice(5))
    const selectedChanged=active!==Math.max(0,selected)
    active=Math.max(0,selected)
    buttons.forEach((button,i)=>{
      const current=i===active
      button.tabIndex=compact||current?0:-1
      button.setAttribute('role',compact?'button':'tab')
      button.removeAttribute(compact?'aria-selected':'aria-expanded')
      button.setAttribute(compact?'aria-expanded':'aria-selected',String(current))
      if(compact&&current)button.setAttribute('aria-disabled','true')
      else button.removeAttribute('aria-disabled')
      panels[i].setAttribute('role',compact?'region':'tabpanel')
      panels[i].hidden=!current
    })
    if((modeChanged||selectedChanged) && (buttons.includes(focused)||panels.includes(focused))){
      const restore=modeChanged&&focused.isConnected&&!focused.hidden?focused:buttons[active]
      restore.focus({preventScroll:modeChanged})
    }
  }
  $('expandExample').onchange=()=>{
    $('activityPanel').classList.toggle('wide',$('expandExample').checked)
    $('preferencePanel').classList.toggle('wide',$('expandExample').checked)
    refresh()
  }
  function refresh(){groupLayout();sections()}
  new ResizeObserver(refresh).observe($('decisions'))
  new ResizeObserver(sections).observe(probe)
  document.fonts.ready.then(refresh)
  return refresh
}
const refreshDecisions=approvedExamples()
