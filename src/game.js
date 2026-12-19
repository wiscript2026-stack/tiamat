(() => {
  'use strict';
  const lessons = [
    {
      topic:'자주 틀리는 질문', sample:'토요일에도 도서관을 여나요?',
      guess:'평일과 같은 시간에 문을 엽니다.',
      lesson:'요일마다 개관 시간이 달라. 이 지점은 토요일에 오후 4시까지, 일요일에는 쉬어.',
      test:'토요일 오후 5시에 책을 빌릴 수 있나요?',
      answers:['네, 평일처럼 저녁까지 운영합니다.', '토요일은 오후 4시에 문을 닫아요. 그 전에 와 주세요.'],
      answer:1, hint:'평일과 토요일의 운영 시간이 달랐다. 지금은 토요일 오후 5시다.',
      note:'요일을 먼저 확인했다. 헛걸음할 뻔한 이용자가 한 시간 일찍 출발했다.',
      skill:'시간과 조건을 구분했다.'
    },
    {
      topic:'처음 보는 예외', sample:'어젯밤에 반납했는데 왜 아직 대출 중이죠?',
      guess:'아직 반납하지 않은 책입니다.',
      lesson:'반납함에 책을 넣은 시각과 사서가 수거해 기록을 바꾸는 시각은 달라. 두 시각을 확인해 봐.',
      test:'오늘 새벽에 반납함에 넣었어요. 아직도 연체라고 떠요.',
      answers:['수거 기록과 반납 시각을 대조해 볼까요?', '연체 표시가 있으니 책을 다시 찾아보세요.'],
      answer:0, hint:'장부가 현실보다 늦게 바뀔 수도 있다. 서로 다른 두 시각을 떠올려 보자.',
      note:'사서가 수거 기록을 확인했다. 그날 반납함을 쓴 47명의 기록도 함께 점검하기로 했다.',
      skill:'기록에서 예외를 찾아냈다.'
    },
    {
      topic:'감정이 담긴 문장', sample:'제가 또 실수했나 봐요. 자꾸 죄송하네요.',
      guess:'실수를 반복하지 않도록 주의하세요.',
      lesson:'이 사람은 걱정하고 있어. 무슨 일이 있었는지 모를 때는 잘못을 단정하지 말고 먼저 물어봐.',
      test:'책이 없어졌어요. 다 제 잘못이겠죠?',
      answers:['다음부터는 책을 잃어버리지 않도록 조심하세요.', '많이 걱정되시겠어요. 마지막으로 보신 곳부터 같이 찾아볼까요?'],
      answer:1, hint:'책이 사라진 이유는 아직 모른다. 상대가 어떤 기분인지 먼저 생각해 보자.',
      note:'이용자가 마지막으로 들른 열람실을 떠올렸다. 잠시 뒤 책을 찾았다는 답장이 왔다.',
      skill:'말에 담긴 감정을 살폈다.'
    }
  ];

  const $ = selector => document.querySelector(selector);
  const home=$('#home'), page=$('#page'), resume=$('[data-action="continue"]');
  const progressKey='tiamat.tm0000.progress.1', soundKey='tiamat.tm0000.settings.1';
  const read = key => {
    try {return JSON.parse(localStorage.getItem(key)) || {};} catch {return {};}
  };
  let toastTimer;
  function notice(text) {
    const toast=$('#toast');
    toast.textContent=text;toast.hidden=false;
    clearTimeout(toastTimer);
    toastTimer=setTimeout(()=>toast.hidden=true,4000);
  }
  function write(key,data) {
    try {localStorage.setItem(key,JSON.stringify(data));}
    catch {notice('저장 공간을 사용할 수 없어 이 창에서만 유지됩니다.');}
  }
  const loaded=read(progressKey);
  const validIndex=i=>Number.isInteger(i)&&i>=0&&i<lessons.length;
  const memory={
    step:loaded.step==='choose' || (['teach','test','done'].includes(loaded.step)&&validIndex(loaded.index)) ? loaded.step:null,
    index:validIndex(loaded.index)?loaded.index:null,
    logs:Array.isArray(loaded.logs)?Array.from(new Set(loaded.logs.filter(validIndex))):[]
  };
  const config=read(soundKey);
  function level(v,dflt) {return Number.isInteger(v)&&v>=0&&v<=100?v:dflt;}
  const settings={music:level(config.music,24),effects:level(config.effects,45),
    muted:config.muted===true,motion:config.motion!==false};
  let screen='title', selected=null, lastItem='new';
  const icon=name=>'<svg class="ic '+(name==='ok'?'complete':name==='lock'?'locked':'')+'" aria-hidden="true"><use href="#'+name+'"/></svg>';
  const action=(id,label,primary=false)=>'<button class="action '+(primary?'primary':'')+'" data-action="'+id+'">'+
    (primary?label+icon('arrow'):icon('back')+label)+'</button>';
  const back=()=>action('home','타이틀로');
  const controls=html=>'<div class="foot-actions">'+html+'</div>';
  const choice=(id,num,label,info='',done=false)=>'<button class="choice" data-action="'+id+'"><span class="num">0'+num+
    '</span><span><b>'+label+'</b>'+(info?'<small>'+info+'</small>':'')+'</span>'+icon(done?'ok':'arrow')+'</button>';
  const line=(label,text)=>'<div class="response"><small>'+label+'</small><b>'+text+'</b></div>';
  const volumeRow=(name,label)=>'<label class="row"><b>'+label+'</b><input aria-label="'+label+
    '" data-volume="'+name+'" type="range" min="0" max="100" step="1" value="'+settings[name]+
    '"><output class="readout">'+settings[name]+'</output></label>';

  function applySettings(save=false) {
    const sound=$('#sound');
    sound.innerHTML=icon(settings.muted?'muted':'volume');
    const label=settings.muted?'소리 켜기':'소리 끄기';
    sound.title=label+' (M)';sound.setAttribute('aria-label',label);
    synth.apply(settings);
    atmosphere.motion(settings.motion);
    if (save) write(soundKey,settings);
  }
  function fullState() {
    const full=Boolean(document.fullscreenElement);
    const btn=$('#fullscreen');
    btn.hidden=!document.fullscreenEnabled;
    btn.innerHTML=icon(full?'collapse':'expand');
    const label=full?'전체 화면 종료':'전체 화면';
    btn.title=label+' (F)';btn.setAttribute('aria-label',label);
  }
  async function fullscreen() {
    try {
      if (document.fullscreenElement) await document.exitFullscreen();
      else await document.documentElement.requestFullscreen();
    } catch {notice('이 창에서는 전체 화면을 사용할 수 없습니다.');}
  }
  function changeMute() {
    settings.muted=!settings.muted;applySettings(true);
    if (!settings.muted) synth.cue();
    if (screen==='settings') updateToggles();
  }
  function updateToggles() {
    for (const key of ['motion','muted']) {
      const row=$('[data-action="'+key+'"]');
      const on=key==='muted'?!settings.muted:settings.motion&&!atmosphere.reduced.matches;
      row.setAttribute('aria-pressed',String(on));
      row.querySelector('.toggle').textContent=row.disabled?'기기에서 끔':on?'켜짐':'꺼짐';
    }
  }
  const currentOptions=()=>Array.from((screen==='title'?home:page).querySelectorAll('button:enabled,input'));
  function select(el,focus=false,quiet=false) {
    if (!el||el.disabled) return;
    if (el!==selected) {
      selected?.closest('.row, button')?.classList.remove('selected');
      selected=el;
      el.closest('.row, button').classList.add('selected');
      if (!quiet) synth.cue('move');
    }
    if (focus) el.focus({preventScroll:true});
  }
  function show(name,code,title,description,content) {
    screen=name;
    document.body.dataset.screen=name;
    const titleMode=name==='title';
    home.hidden=!titleMode;
    page.hidden=titleMode;
    $('#esc-hint').hidden=titleMode;
    resume.disabled=!memory.step;
    resume.title=memory.step?'저장된 학습에서 계속합니다.':'아직 저장된 학습이 없습니다.';
    const status={choose:'학습 대기 중',teach:'학습 중',test:'평가 중',miss:'평가 중',done:'학습 완료'};
    $('#status').textContent=status[name]||status[memory.step]||'학습 대기 중';
    page.innerHTML=titleMode?'':'<div><div class="eyebrow">'+code+'</div><h2>'+title+'</h2>'+
      (description?'<p class="copy">'+description+'</p>':'')+content+'</div>';
    const defaultButton=titleMode?home.querySelector('[data-action="'+lastItem+'"]'):null;
    select(defaultButton||currentOptions()[0],false,true);
    if (document.activeElement?.closest('main')) document.activeElement.blur();
    if (name==='settings') updateToggles();
  }
  function save(step,index=memory.index) {
    memory.step=step;
    memory.index=index;
    if (step==='done'&&!memory.logs.includes(index)) memory.logs.push(index);
    write(progressKey,memory);
    playStep(step);
  }
  function playStep(step) {
    const data=lessons[memory.index];
    switch (step) {
      case 'choose':
        show(step,'TM-0000   /   01','첫 번째 학습',
          '다섯 명의 엔지니어가 나를 깨웠다.\n오늘 개발자에게 보여줄 수 있는 문장은 하나뿐이다.\n나는 무엇을 물어볼까?',
          '<div class="choices">'+lessons.map((x,i)=>choice('sample-'+i,i+1,x.topic,'“'+x.sample+'”',memory.logs.includes(i))).join('')+
          '</div>'+controls(back()));
        select(currentOptions()[lessons.findIndex((_,i)=>!memory.logs.includes(i))],false,true);
        break;
      case 'teach':
        show(step,'TM-0000   /   02',data.topic,'“'+data.sample+'”',
          '<div class="summary">'+line('나의 첫 예측',data.guess)+line('데이터 담당 리의 피드백',data.lesson)+'</div>'+
          controls(action('test','새로운 질문에 답하기',true)+back()));
        break;
      case 'test':
        show(step,'TM-0000   /   03','처음 보는 질문','“'+data.test+'”',
          '<div class="choices">'+data.answers.map((x,i)=>choice('reply-'+i,i+1,x)).join('')+
          '</div>'+controls(action('review','피드백 다시 보기')+back()));
        break;
      case 'miss':
        show(step,'TM-0000   /   03','다시 생각해 보자',data.hint,
          controls(action('test','다시 답하기',true)+action('review','피드백 다시 보기')+back()));
        break;
      case 'done':
        show(step,'TM-0000   /   04',memory.logs.length===lessons.length?'첫 실험 완료':'학습 완료',data.note,
          '<div class="summary">'+line('내가 배운 것',data.skill)+line('연구 기록   ·   '+memory.logs.length+' / 3', data.topic)+'</div>'+
          controls((memory.logs.length===lessons.length?action('logs','연구 기록 보기',true):action('again','다른 사례 학습',true))+back()));
        break;
    }
  }
  function openLogs() {
    show('logs','TIAMAT   /   ARCHIVE','연구 기록',
      '2020년 9월, 미국 캘리포니아.\nTiamat의 엔지니어 다섯 명이 만든 언어 모델, TM-0000.\n내 첫 임무는 도서관 문의에 답하는 일이다.',
      '<div class="choices">'+lessons.map((x,i)=>{
        const done=memory.logs.includes(i);
        return '<div class="choice">'+icon(done?'ok':'lock')+'<span><b>'+x.topic+
          '</b><small>'+(done?x.skill:'아직 학습하지 않은 사례')+'</small></span></div>';
      }).join('')+'</div>'+controls(back()));
  }
  function openSettings() {
    const toggle=(id,text,disabled=false)=>'<button class="row" data-action="'+id+'"'+(disabled?' disabled':'')+'><b>'+text+'</b><span class="toggle"></span></button>';
    show('settings','TIAMAT   /   SYSTEM','설정','',
      '<div class="controls">'+toggle('muted','전체 소리')+volumeRow('music','배경 음악')+volumeRow('effects','효과음')+
      toggle('motion','화면 움직임',atmosphere.reduced.matches)+'</div>'+controls(back()));
  }
  function execute(id) {
    if (screen==='title') lastItem=id;
    if (id==='muted') return changeMute();
    if (id.startsWith('reply-')) {
      if (Number(id.slice(-1))===lessons[memory.index].answer) {
        synth.cue('learn');save('done');
      } else {synth.cue('miss');playStep('miss');}
      return;
    }
    synth.cue(id==='home'?'back':'press');
    if (id.startsWith('sample-')) {save('teach',Number(id.slice(-1)));return;}
    switch(id) {
      case 'new':
        if (memory.step) show('confirm','TM-0000   /   RESET','다시 시작할까?',
          '진행 중인 학습은 처음으로 돌아간다.\n이미 채운 연구 기록은 남아 있다.',
          controls(action('home','취소')+action('start','새 게임 시작',true)));
        else save('choose',null);
        break;
      case 'start':case 'again':save('choose',null);break;
      case 'continue':playStep(memory.step);break;
      case 'review':save('teach');break;
      case 'test':save('test');break;
      case 'home':show('title');break;
      case 'settings':openSettings();break;
      case 'logs':openLogs();break;
      case 'motion':settings.motion=!settings.motion;applySettings(true);updateToggles();break;
    }
  }
  const stage=$('#stage');
  stage.addEventListener('input',e=>{
    if (!e.target.matches('input[data-volume]')) return;
    const input=e.target;
    settings[input.dataset.volume]=input.valueAsNumber;
    input.nextElementSibling.value=input.value;
    applySettings(true);
  });
  stage.addEventListener('change',e=>{if(e.target.dataset.volume==='effects') synth.cue();});
  stage.addEventListener('click',e=>{
    const button=e.target.closest('button:enabled');
    if (button) execute(button.dataset.action);
  });
  stage.addEventListener('focusin',e=>select(e.target));
  stage.addEventListener('pointermove',e=>{
    if (e.pointerType==='touch') return;
    const el=e.target.closest('button:enabled,input');
    if(el) select(el);
  });
  $('#sound').addEventListener('click',changeMute);
  $('#fullscreen').addEventListener('click',fullscreen);
  document.addEventListener('fullscreenchange',fullState);
  document.addEventListener('pointerdown',synth.unlock,{capture:true});
  document.addEventListener('keydown',e=>{
    if (e.ctrlKey||e.metaKey||e.altKey||e.isComposing) return;
    synth.unlock();
    const key=e.key.toLowerCase();
    if (key==='arrowup'||key==='arrowdown') {
      e.preventDefault();
      const opts=currentOptions();
      const offset=key==='arrowdown'?1:-1;
      select(opts[(opts.indexOf(selected)+offset+opts.length)%opts.length],true);
    } else if (key==='enter'||key===' ') {
      if (e.target.closest('.utility')) return;
      e.preventDefault();
      if (!e.repeat && selected?.matches('button:enabled')) selected.click();
    } else if (!e.repeat) {
      if (key==='escape'&&screen!=='title') execute('home');
      if (key==='m') changeMute();
      if (key==='f'&&document.fullscreenEnabled) fullscreen();
    }
  });
  atmosphere.reduced.addEventListener('change',()=>{if(screen==='settings') openSettings();});
  applySettings();fullState();
  lastItem=memory.step?'continue':'new';
  show('title');
})();
