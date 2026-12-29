import { t } from '@/i18n';
import { getAudioGraph } from '@/providers/audio-graph';
import { type MusicPlayer } from '@/types/music-player';
import { createPlugin } from '@/utils';

// The volume slider changes the signal before it reaches the audio graph, so a
// compressor would see a turned down track as a quiet one and boost it back.
// Taken before "exponential-volume" can replace the property: the real value is needed.
// This file is also loaded in the main process, where there are no DOM classes.
const getElementVolume =
  typeof HTMLMediaElement === 'undefined'
    ? null
    : Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'volume')!
        .get!;

const MIN_VOLUME = 0.0001;

let stopCompressor: (() => void) | null = null;

const startCompressor = ({
  audioContext,
  mediaSource,
  audioSource,
}: Compressor) => {
  if (stopCompressor) return;

  const video = mediaSource.mediaElement;

  const compressor = audioContext.createDynamicsCompressor();
  compressor.threshold.value = -50;
  compressor.ratio.value = 12;
  compressor.knee.value = 40;
  compressor.attack.value = 0;
  compressor.release.value = 0.25;

  const undoVolume = audioContext.createGain();
  const applyVolume = audioContext.createGain();
  const syncVolume = () => {
    const volume = getElementVolume!.call(video) as number;
    undoVolume.gain.value = 1 / Math.max(volume, MIN_VOLUME);
    applyVolume.gain.value = volume;
  };
  syncVolume();
  video.addEventListener('volumechange', syncVolume);

  audioSource.disconnect(audioContext.destination);
  audioSource
    .connect(undoVolume)
    .connect(compressor)
    .connect(applyVolume)
    .connect(audioContext.destination);

  stopCompressor = () => {
    stopCompressor = null;
    video.removeEventListener('volumechange', syncVolume);
    audioSource.disconnect(undoVolume);
    applyVolume.disconnect();
    audioSource.connect(audioContext.destination);
  };
};

const audioCanPlayHandler = ({ detail }: CustomEvent<Compressor>) =>
  startCompressor(detail);

const ensureAudioContextLoad = (playerApi: MusicPlayer) => {
  const videoDetails = playerApi.getPlayerResponse()?.videoDetails;
  if (
    !videoDetails ||
    playerApi.getPlayerState() !== 1 ||
    stopCompressor
  ) {
    return;
  }

  playerApi.loadVideoById(
    videoDetails.videoId,
    playerApi.getCurrentTime(),
    playerApi.getUserPlaybackQualityPreference(),
  );
};

export default createPlugin({
  name: () => t('plugins.audio-compressor.name'),
  description: () => t('plugins.audio-compressor.description'),

  renderer: {
    onPlayerApiReady(playerApi) {
      ensureAudioContextLoad(playerApi);
    },

    start() {
      document.addEventListener('peard:audio-can-play', audioCanPlayHandler, {
        passive: true,
      });
      const graph = getAudioGraph();
      if (graph) startCompressor(graph);
    },

    stop() {
      document.removeEventListener('peard:audio-can-play', audioCanPlayHandler);
      stopCompressor?.();
    },
  },
});
