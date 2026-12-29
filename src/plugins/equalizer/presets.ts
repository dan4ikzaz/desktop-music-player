export const defaultPresets = ['bass-booster', 'bright'] as const;
export type Preset = (typeof defaultPresets)[number];

export type FilterConfig = {
  type: BiquadFilterType;
  frequency: number;
  Q: number;
  gain: number;
};

export const presetConfigs: Record<Exclude<Preset, 'bright'>, FilterConfig> = {
  'bass-booster': {
    type: 'lowshelf',
    frequency: 80,
    Q: 100,
    gain: 12.0,
  },
};

// Attenuation (dB) before the boost, so that loud tracks do not clip
export const BRIGHT_HEADROOM = -2;
export const brightFilters: FilterConfig[] = [
  { type: 'peaking', frequency: 3500, Q: 0.7, gain: 1.5 },
  { type: 'highshelf', frequency: 8000, Q: 1, gain: 4 },
];
