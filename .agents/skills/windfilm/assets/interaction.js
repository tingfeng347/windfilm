function createInteraction({status}) {
  let bright;
  function setLight(enabled) {
    bright = enabled;
    status({label: bright ? '恢复曝光' : '提亮暗面'});
  }
  return {
    reset() { setLight(false); },
    action() { setLight(!bright); },
    uniform(slot, values) {
      if (slot === 0 && bright) values[22] = 2.5;
    }
  };
}
