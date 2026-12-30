import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { logIn } from './helpers.ts';

test('logs in against the test server', async ({ app, screen }) => {
  await logIn({ app, screen });

  // Signed in: the file list, or the app's update dialog if GitHub has a newer release.
  await expect(screen.getByText(/^My files$|^New version/)).toBeVisible({ timeout: 20_000 });
});
