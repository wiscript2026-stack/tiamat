// Three independent layers: a still portrait, neural impulses, and dust in the air.
const atmosphere = (() => {
  const canvas = document.querySelector('#motes');
  const portrait = document.querySelector('.portrait');
  const ctx = canvas.getContext('2d');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  let animation = true, frame = 0, last = 0, w, h, head;
  const mote = () => ({
    x: Math.random(), y: Math.random(), speed: 0.2 + Math.random(),
    r: Math.random() ** 3 * 1.4 + 0.32, phase: Math.random() * 6.28
  });
  const dust = Array.from({length: 122}, mote);
  // Quadratic paths in the 1672 x 941 art's coordinate space.
  const arcs = [
    [1140,229,990,244], [1075,328,1014,407], [1321,227,1542,210],
    [1306,413,1492,447], [1300,518,1151,641], [1240,191,1382,70],
    [1072,290,962,161], [1368,286,1623,338], [1295,363,1448,536]
  ];
  function resize() {
    w = canvas.clientWidth; h = canvas.clientHeight;
    const dpi = Math.min(window.devicePixelRatio || 1, 1.5);
    canvas.width = w*dpi; canvas.height = h*dpi;
    ctx?.setTransform(dpi,0,0,dpi,0,0);
    head = portrait.getBoundingClientRect();
  }
  function point(x,y,r,alpha,color) {
    ctx.fillStyle = color;
    ctx.globalAlpha = alpha * .13;
    ctx.beginPath();ctx.arc(x,y,r*3.8,0,Math.PI*2);ctx.fill();
    ctx.globalAlpha = alpha;
    ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();
  }
  function render(ms) {
    frame = requestAnimationFrame(render);
    if (ms-last < 1000/30 - 1) return;
    last = ms;
    const t = ms/1000;
    ctx.clearRect(0,0,w,h);
    for (const p of dust) {
      const x = p.x*w + Math.sin(t*.28+p.phase)*14;
      const y = ((p.y + 1 - (t*.013*p.speed)%1) % 1) * h;
      const brightness = (.65 + .34*Math.sin(p.phase+t*p.speed))*(p.x<.48?.29:.53);
      point(x,y,p.r,brightness,p.phase<.85?'#ffce79':'#96ffe9');
    }
    ctx.save();
    const scale = head.width / 1672;
    ctx.translate(head.left,head.top);
    ctx.scale(scale,scale);
    for (let i=0;i<arcs.length;i++) {
      const [ax,ay,bx,by]=arcs[i];
      const u=(t/(4+i*.37)+i*.342)%1;
      if (u>.64) continue;
      for (let k=0;k<11;k++) {
        const f = u/.64-k*.006;
        if (f < 0) continue;
        const q = 1-f;
        point(1219*q*q + 2*ax*f*q + bx*f*f, 334*q*q + 2*ay*f*q + by*f*f,
          2-k*.15, Math.sin(Math.PI*f)*(1-k/11)*.92, f>.39 ? '#a8ffec':'#ffe4a4');
      }
    }
    ctx.restore();
  }
  function motion(enabled) {
    animation=enabled;
    cancelAnimationFrame(frame);
    const stopped = !enabled || reduced.matches || document.hidden;
    document.body.classList.toggle('still',stopped);
    if (!ctx) return;
    if (stopped) ctx.clearRect(0,0,w,h);
    else frame=requestAnimationFrame(render);
  }
  resize();
  window.addEventListener('resize',resize);
  reduced.addEventListener('change',()=>motion(animation));
  document.addEventListener('visibilitychange',()=>motion(animation));
  return {motion, reduced};
})();

// Original ambient chord and short UI cues. Audio only starts on a user gesture.
const synth = (() => {
  let context, master, pad, effects;
  let prefs;
  function gain(to,amt=0) {
    const g=context.createGain();g.gain.value=amt;g.connect(to);
    return g;
  }
  function wave(to,hz,type='sine') {
    const osc=context.createOscillator();
    osc.type=type;osc.frequency.value=hz;osc.connect(to);osc.start();
    return osc;
  }
  function apply(settings) {
    prefs=settings;
    if (!context) return;
    const time=context.currentTime;
    master.gain.setTargetAtTime(prefs.muted||document.hidden ? 0:1,time,.05);
    pad.gain.setTargetAtTime(prefs.music/100,time,.15);
    effects.gain.setTargetAtTime(prefs.effects/100,time,.03);
  }
  function unlock() {
    if (!window.AudioContext) return;
    if (!context) {
      context = new AudioContext();
      master=gain(context.destination);pad=gain(master);effects=gain(master);
      [110,164.81,220,277.18,329.63,493.88].forEach((hz,i) => {
        const amount=.10/(1+i*.43);
        const voice=gain(pad,amount);
        wave(voice,hz);
        wave(gain(voice.gain,amount*.68),.037+i*.013);
      });
      apply(prefs);
    }
    if (context.state==='suspended') context.resume().catch(()=>{});
  }
  function cue(kind='press') {
    if (!context || prefs.muted || !prefs.effects) return;
    const notes={move:[640],press:[440,659.26],back:[440,330],learn:[330,494,659,831],miss:[293,220]};
    notes[kind].forEach((hz,i)=>{
      const t=context.currentTime+i*.075;
      const len=kind==='move'?.059:kind==='learn'?.92:.26;
      const env=gain(effects);
      const osc=wave(env,hz);
      env.gain.setValueAtTime(0,t);
      env.gain.linearRampToValueAtTime(kind==='move'?.055:.115,t+.009);
      env.gain.exponentialRampToValueAtTime(.00001,t+len);
      osc.stop(t+len+.02);
      osc.onended=()=>env.disconnect();
    });
  }
  document.addEventListener('visibilitychange',()=>apply(prefs));
  return {apply,unlock,cue};
})();
