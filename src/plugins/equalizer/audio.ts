import {
  brightFilters,
  BRIGHT_HEADROOM,
  presetConfigs,
  type FilterConfig,
} from './presets';

import type { EqualizerPluginConfig } from './index';

let appliedNodes: AudioNode[] = [];

const createFilter = (
  audioContext: AudioContext,
  { type, frequency, Q, gain }: FilterConfig,
) => {
  const filter = audioContext.createBiquadFilter();
  filter.type = type;
  filter.frequency.value = frequency; // filter frequency in Hz
  filter.Q.value = Q;
  filter.gain.value = gain; // filter gain in dB
  return filter;
};

/** Removes all filters, the original signal is played as is */
export const resetEqualizer = ({ mediaSource, audioSource }: Compressor) => {
  mediaSource.disconnect();
  appliedNodes.forEach((node) => node.disconnect());
  appliedNodes = [];
  mediaSource.connect(audioSource);
};

export const applyEqualizer = (
  graph: Compressor,
  { filters, presets }: EqualizerPluginConfig,
) => {
  const { audioContext, mediaSource, audioSource } = graph;
  resetEqualizer(graph);

  // These filters are mixed with the original signal
  const parallelFilters = presets['bass-booster']
    ? [...filters, presetConfigs['bass-booster']]
    : filters;
  parallelFilters.forEach((config) => {
    const filter = createFilter(audioContext, config);
    mediaSource.connect(filter);
    filter.connect(audioSource);
    appliedNodes.push(filter);
  });

  // This one replaces the original signal, otherwise bass and mids get louder
  if (presets.bright) {
    const headroom = audioContext.createGain();
    headroom.gain.value = 10 ** (BRIGHT_HEADROOM / 20);
    const chain = [
      headroom,
      ...brightFilters.map((config) => createFilter(audioContext, config)),
    ];

    mediaSource.disconnect(audioSource);
    chain
      .reduce<AudioNode>((prev, node) => prev.connect(node), mediaSource)
      .connect(audioSource);
    appliedNodes.push(...chain);
  }
};
