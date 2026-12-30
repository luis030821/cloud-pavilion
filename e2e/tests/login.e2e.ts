import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';

// Assumes an English device.
test('login screen rejects an empty server address', async ({ app, screen }) => {
  await app.clearState();
  await app.open();

  await expect(screen.getByText('Server address')).toBeVisible();
  await screen.getByRole('button', { name: 'Log in' }).tap();

  await expect(screen.getByText('The server configuration is not valid')).toBeVisible();
});
