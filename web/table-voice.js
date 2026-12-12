// One instance belongs to one mounted Flutter table. Joining always needs a tap.
window.createTableVoice = function (url, token, notify) {
  let session;
  const emit = (phase, extra = {}) =>
    notify(JSON.stringify({ phase, ...extra }));
  function report(s) {
    emit("joined", {
      you: s.you,
      muted: s.muted,
      people: s.people,
      silenced: [...s.silenced],
      suspended: s.context.state !== "running",
    });
  }
  function finish(s, error = "") {
    if (session !== s || !s) return;
    session = null;
    clearTimeout(s.timer);
    window.removeEventListener("pagehide", s.hide);
    for (const track of s.media?.getTracks() ?? []) track.stop();
    s.socket?.close();
    s.source?.disconnect();
    s.node?.disconnect();
    if (s.node) s.node.port.close();
    if (s.context && s.context.state !== "closed")
      s.context.close().catch(() => {});
    emit("off", { error });
  }
  function capture(s) {
    s.node.port.postMessage({
      type: "capture",
      enabled: !s.muted && s.people.length > 1,
    });
  }
  function roster(s, data) {
    for (const previous of s.people) {
      const current = data.people.find((p) => p.id === previous.id);
      if (!current || current.muted)
        s.node.port.postMessage({ type: "clear", id: previous.id });
      if (!current) s.silenced.delete(previous.id);
    }
    s.people = data.people;
    s.you = data.you;
    clearTimeout(s.timer);
    capture(s);
    report(s);
  }
  async function join() {
    if (session) return;
    if (!window.isSecureContext)
      return emit("off", {
        error: "Open this table using HTTPS to use your phone’s microphone.",
      });
    if (!navigator.mediaDevices?.getUserMedia || !window.AudioWorkletNode)
      return emit("off", {
        error:
          "This browser does not support table voice. Try a current Safari or Chrome browser.",
      });
    const s = { muted: false, people: [], silenced: new Set() };
    session = s;
    s.hide = () => finish(s);
    window.addEventListener("pagehide", s.hide);
    emit("joining");
    try {
      s.context = new AudioContext({ latencyHint: "interactive" });
      const resumed = s.context.resume();
      // Observe rejections immediately, including while the permission sheet is open.
      resumed.catch(() => {});
      const media = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          channelCount: 1,
        },
        video: false,
      });
      if (session !== s) {
        for (const t of media.getTracks()) t.stop();
        return;
      }
      s.media = media;
      media.getAudioTracks()[0].onended = () =>
        finish(s, "Microphone disconnected. Join again to pick it up.");
      s.timer = setTimeout(
        () => finish(s, "Voice could not connect. Try joining again."),
        15000,
      );
      await Promise.all([
        resumed,
        s.context.audioWorklet.addModule(
          new URL("voice-processor.js", document.baseURI),
        ),
      ]);
      if (session !== s) return;
      s.node = new AudioWorkletNode(s.context, "table-speech", {
        outputChannelCount: [1],
      });
      s.source = s.context.createMediaStreamSource(media);
      s.source.connect(s.node);
      s.node.connect(s.context.destination);
      s.node.onprocessorerror = () =>
        finish(s, "Table audio stopped. Join voice again.");
      const endpoint = new URL(url);
      endpoint.protocol = endpoint.protocol === "https:" ? "wss:" : "ws:";
      const socket = (s.socket = new WebSocket(endpoint));
      socket.binaryType = "arraybuffer";
      socket.onopen = () => {
        if (session === s) socket.send(JSON.stringify({ type: "join", token }));
      };
      s.context.onstatechange = () => {
        if (session === s && s.you) report(s);
      };
      socket.onclose = (e) =>
        finish(
          s,
          e.code === 1008
            ? "Voice needs an available seat in this room. Close voice in any other tab and try again."
            : "Voice disconnected. You can join again.",
        );
      socket.onmessage = ({ data }) => {
        if (session !== s) return;
        if (typeof data === "string") {
          roster(s, JSON.parse(data));
          return;
        }
        if (data.byteLength !== 641) return;
        const id = new Uint8Array(data, 0, 1)[0];
        if (!s.silenced.has(id)) {
          const pcm = data.slice(1);
          s.node.port.postMessage({ type: "audio", id, pcm }, [pcm]);
        }
      };
      s.node.port.onmessage = ({ data }) => {
        if (
          session === s &&
          !s.muted &&
          s.you &&
          socket.readyState === WebSocket.OPEN &&
          socket.bufferedAmount < 4096
        )
          socket.send(data);
      };
    } catch (e) {
      const messages = {
        NotAllowedError:
          "Microphone access was denied. Allow it in your browser’s site settings, then join again.",
        NotFoundError: "No microphone found. Connect one and join again.",
        NotReadableError:
          "Your microphone is busy. Check your audio device and try again.",
      };
      finish(
        s,
        messages[e.name] ??
          "Voice could not start. Check your microphone and try again.",
      );
    }
  }
  return {
    join,
    leave() {
      finish(session);
    },
    mute() {
      const s = session;
      if (!s?.you || s.socket.readyState !== WebSocket.OPEN) return;
      s.muted = !s.muted;
      for (const track of s.media.getAudioTracks()) track.enabled = !s.muted;
      capture(s);
      s.socket.send(JSON.stringify({ type: "mute", muted: s.muted }));
      report(s);
    },
    silence(id) {
      const s = session;
      if (!s?.you || id === s.you) return;
      if (s.silenced.has(id)) s.silenced.delete(id);
      else {
        s.silenced.add(id);
        s.node.port.postMessage({ type: "clear", id });
      }
      report(s);
    },
    resume() {
      const s = session;
      s?.context
        ?.resume()
        .catch(() => finish(s, "Audio could not resume. Join voice again."));
    },
  };
};
