import { t } from '@/i18n';
import { getAudioGraph } from '@/providers/audio-graph';
import { createPlugin } from '@/utils';

import { applyEqualizer, resetEqualizer } from './audio';
import { defaultPresets, type Preset, type FilterConfig } from './presets';

import type { MenuTemplate } from '@/menu';
import type { MenuContext } from '@/types/contexts';

export type EqualizerPluginConfig = {
  enabled: boolean;
  filters: FilterConfig[];
  presets: { [preset in Preset]: boolean };
};

export default createPlugin({
  name: () => t('plugins.equalizer.name'),
  description: () => t('plugins.equalizer.description'),
  restartNeeded: false,
  addedVersion: '3.7.X',
  config: {
    enabled: false,
    filters: [],
    presets: { 'bass-booster': false, 'bright': false },
  } as EqualizerPluginConfig,
  menu: async ({
    getConfig,
    setConfig,
    refresh,
  }: MenuContext<EqualizerPluginConfig>): Promise<MenuTemplate> => {
    const config = await getConfig();

    return [
      {
        label: t('plugins.equalizer.menu.presets.label'),
        type: 'submenu',
        submenu: defaultPresets.map((preset) => ({
          label: t(`plugins.equalizer.menu.presets.list.${preset}`),
          // Not a radio: it must be possible to turn off the active preset
          type: 'checkbox',
          checked: config.presets[preset],
          async click(item) {
            await setConfig({
              presets: {
                'bass-booster': false,
                'bright': false,
                [preset]: item.checked,
              },
            });
            await refresh();
          },
        })),
      },
    ];
  },
  renderer: {
    config: null as EqualizerPluginConfig | null,
    audioCanPlayListener: null as
      | ((event: CustomEvent<Compressor>) => void)
      | null,

    async start({ getConfig }) {
      this.config = await getConfig();

      const graph = getAudioGraph();
      if (graph) {
        applyEqualizer(graph, this.config);
        return;
      }

      this.audioCanPlayListener = ({ detail }) => {
        if (this.config) applyEqualizer(detail, this.config);
      };
      document.addEventListener(
        'peard:audio-can-play',
        this.audioCanPlayListener,
        { once: true, passive: true },
      );
    },
    onConfigChange(newConfig) {
      this.config = newConfig;

      const graph = getAudioGraph();
      if (graph) applyEqualizer(graph, newConfig);
    },
    stop() {
      if (this.audioCanPlayListener) {
        document.removeEventListener(
          'peard:audio-can-play',
          this.audioCanPlayListener,
        );
      }

      const graph = getAudioGraph();
      if (graph) resetEqualizer(graph);
    },
  },
});
