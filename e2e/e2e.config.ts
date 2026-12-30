import type { E2EConfig } from 'e2e';
import { mobile } from '@e2e-dev/mobile';

// Build and install the app first (see README.md).
const app = { bundleId: 'com.cloudpavilion.app' };

export default {
  targets: [{ name: 'android', engine: mobile({ platform: 'android' }), app }],
  workers: 1,
  // shortcut: mobile fill() is sometimes refused ("Field focus was refused"); drop once fixed upstream.
  retries: 1,
} satisfies E2EConfig;
