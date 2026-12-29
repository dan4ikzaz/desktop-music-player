let audioGraph: Compressor | null = null;

export const setAudioGraph = (graph: Compressor) => {
  audioGraph = graph;
};

/**
 * Audio nodes of the player, `null` until the first track is ready to play.
 * Lets plugins enabled in the middle of a track start working immediately,
 * without waiting for the next `peard:audio-can-play` event.
 */
export const getAudioGraph = () => audioGraph;
