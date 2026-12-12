// Capture speech at the wire rate and mix the other seats at the device rate.
// The microphone input is never connected directly to the speaker output.
class TableSpeechProcessor extends AudioWorkletProcessor {
  constructor() {
    super();
    this.rate = 16000 / sampleRate;
    this.capture = false;
    this.listeners = new Map();
    this.resetCapture();
    this.port.onmessage = ({ data }) => {
      if (data.type === "capture") {
        this.capture = data.enabled;
        if (!this.capture) this.resetCapture();
      } else if (data.type === "clear") {
        this.listeners.delete(data.id);
      } else if (data.type === "audio") {
        let stream = this.listeners.get(data.id);
        if (!stream) {
          stream = { frames: [], offset: 0, playing: false };
          this.listeners.set(data.id, stream);
        }
        if (stream.frames.length >= 10) {
          stream.frames.shift();
          stream.offset = 0;
        }
        stream.frames.push(new Int16Array(data.pcm));
      }
    };
  }
  resetCapture() {
    this.frame = new Int16Array(320);
    this.index = this.phase = this.sum = this.samples = 0;
  }
  process(inputs, outputs) {
    const input = inputs[0][0],
      output = outputs[0][0];
    if (input && this.capture) {
      for (const value of input) {
        this.sum += value;
        this.samples++;
        this.phase += this.rate;
        if (this.phase < 1) continue;
        this.phase -= 1;
        this.frame[this.index++] =
          Math.max(-1, Math.min(1, this.sum / this.samples)) * 32767;
        this.sum = this.samples = 0;
        if (this.index === this.frame.length) {
          const pcm = this.frame.buffer;
          this.port.postMessage(pcm, [pcm]);
          this.frame = new Int16Array(320);
          this.index = 0;
        }
      }
    }
    for (const stream of this.listeners.values()) {
      // Start with 40 ms buffered, then play continuously through the queue.
      if (!stream.playing && stream.frames.length < 2) continue;
      stream.playing = true;
      for (let i = 0; i < output.length; i++) {
        const frame = stream.frames[0];
        if (!frame) {
          stream.playing = false;
          break;
        }
        const j = Math.floor(stream.offset);
        const next = frame[j + 1] ?? stream.frames[1]?.[0] ?? frame[j];
        output[i] +=
          (frame[j] + (next - frame[j]) * (stream.offset - j)) / 32768;
        stream.offset += this.rate;
        if (stream.offset >= frame.length) {
          stream.offset -= frame.length;
          stream.frames.shift();
        }
      }
    }
    for (let i = 0; i < output.length; i++)
      output[i] = Math.max(-1, Math.min(1, output[i]));
    return true;
  }
}
registerProcessor("table-speech", TableSpeechProcessor);
