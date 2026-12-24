// Keep the HUD, canvas and pointer controls together in native browser fullscreen.
{
  const button = document.getElementById('fullscreen');
  const root = document.documentElement;
  const enter = root.requestFullscreen || root.webkitRequestFullscreen;
  const exit = document.exitFullscreen || document.webkitExitFullscreen;
  const active = () => document.fullscreenElement || document.webkitFullscreenElement;
  function sync() {
    const full = !!active();
    button.title = full ? '退出全屏' : '浏览器全屏';
    button.setAttribute('aria-label',button.title);
    button.setAttribute('aria-pressed',String(full));
    button.querySelector('path').setAttribute('d',full
      ? 'M3 8h5V3m8 0v5h5M3 16h5v5m8 0v-5h5'
      : 'M8 3H3v5m18 0V3h-5M8 21H3v-5m18 0v5h-5');
  }
  if (enter && exit && (document.fullscreenEnabled ?? document.webkitFullscreenEnabled)) {
    button.hidden = false;
    document.addEventListener('fullscreenchange',sync);
    document.addEventListener('webkitfullscreenchange',sync);
    sync();
    button.onclick = async () => {
      button.blur();
      try {
        if (active()) await exit.call(document);
        else await enter.call(root);
      } catch {
        sync();
        button.title = '浏览器未允许全屏';
      }
    };
  }
}
