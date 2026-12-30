import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.automanbey.showmethemoney',
  appName: 'Aytoman Global',
  webDir: 'dist',
  android: { allowMixedContent: false },
  server: { androidScheme: 'https' }
};

export default config;
