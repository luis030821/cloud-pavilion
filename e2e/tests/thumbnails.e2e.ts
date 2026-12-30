import { readFileSync } from 'node:fs';
import { crc32, deflateSync, inflateSync } from 'node:zlib';
import { test } from '@e2e-dev/mobile';
import { expect } from 'e2e';
import { logIn } from './helpers.ts';

// The server as seen from the host, where the test itself runs.
const api = 'http://localhost:5213/api/v4';

// Colors the app's own UI never uses, so finding them means the thumbnail is on screen.
type Rgb = [number, number, number];
const pink: Rgb = [230, 40, 150];
const teal: Rgb = [20, 190, 190];

function solidPng([r, g, b]: Rgb, size = 256): Buffer {
  const chunk = (type: string, data: Buffer) => {
    const body = Buffer.concat([Buffer.from(type), data]);
    const out = Buffer.alloc(body.length + 8);
    out.writeUInt32BE(data.length, 0);
    body.copy(out, 4);
    out.writeUInt32BE(crc32(body), body.length + 4);
    return out;
  };
  const header = Buffer.alloc(13);
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
  header.set([8, 2], 8); // 8 bits per channel, RGB
  const row = Buffer.from([0, ...Array(size).fill([r, g, b]).flat()]);
  const pixels = Buffer.concat(Array(size).fill(row));
  return Buffer.concat([
    Buffer.from('\x89PNG\r\n\x1a\n', 'latin1'),
    chunk('IHDR', header),
    chunk('IDAT', deflateSync(pixels)),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

/** Counts the pixels of an 8-bit RGB(A) screenshot that are close to `color`. */
function countPixels(file: string, color: Rgb): number {
  const png = readFileSync(file);
  const width = png.readUInt32BE(16);
  const channels = png[25] === 6 ? 4 : 3;
  const data: Buffer[] = [];
  for (let at = 8; at < png.length; at += png.readUInt32BE(at) + 12) {
    if (png.toString('latin1', at + 4, at + 8) === 'IDAT') {
      data.push(png.subarray(at + 8, at + 8 + png.readUInt32BE(at)));
    }
  }
  const raw = inflateSync(Buffer.concat(data));
  const stride = width * channels;
  let above = Buffer.alloc(stride);
  let found = 0;
  for (let at = 0; at < raw.length; at += stride + 1) {
    const filter = raw[at]!;
    const line = Buffer.from(raw.subarray(at + 1, at + 1 + stride));
    for (let i = 0; i < stride; i++) {
      const a = i < channels ? 0 : line[i - channels]!;
      const b = above[i]!;
      const c = i < channels ? 0 : above[i - channels]!;
      const p = a + b - c;
      const paeth =
        Math.abs(p - a) <= Math.abs(p - b) && Math.abs(p - a) <= Math.abs(p - c)
          ? a
          : Math.abs(p - b) <= Math.abs(p - c)
            ? b
            : c;
      line[i] = line[i]! + [0, a, b, (a + b) >> 1, paeth][filter]!;
    }
    for (let i = 0; i < stride; i += channels) {
      if (color.every((v, k) => Math.abs(line[i + k]! - v) < 16)) found++;
    }
    above = line;
  }
  return found;
}

async function call(path: string, init: RequestInit, token?: string) {
  const response = await fetch(api + path, {
    ...init,
    headers: {
      'Content-Type': 'application/json',
      ...(token && { Authorization: `Bearer ${token}` }),
      ...init.headers,
    },
  });
  const body = await response.json();
  if (body.code !== 0) throw new Error(`${path}: ${body.msg}`);
  return body.data;
}

/** Creates or overwrites thumb.png in the test account. */
async function upload(color: Rgb) {
  const session = await call('/session/token', {
    method: 'POST',
    body: JSON.stringify({ email: 'e2e@example.com', password: 'e2e-password' }),
  });
  const token = session.token.access_token;
  const root = await call('/file?uri=cloudreve%3A%2F%2Fmy', {}, token);
  const data = solidPng(color);
  const target = await call(
    '/file/upload',
    {
      method: 'PUT',
      body: JSON.stringify({
        uri: 'cloudreve://my/thumb.png',
        size: data.length,
        policy_id: root.storage_policy.id,
        entity_type: 'version',
      }),
    },
    token,
  );
  await call(
    `/file/upload/${target.session_id}/0`,
    { method: 'POST', headers: { 'Content-Type': 'application/octet-stream' }, body: data },
    token,
  );
}

test('grid thumbnails survive a restart and follow overwritten files', async ({ app, screen }) => {
  const visible = async (color: Rgb) => countPixels(await app.screenshot(), color);
  const shows = (color: Rgb) =>
    expect.poll(() => visible(color), { timeout: 30_000 }).toBeGreaterThan(3_000);

  await upload(pink);
  await logIn({ app, screen });
  // The update dialog covers the list, but only if GitHub has a newer release.
  const later = screen.getByRole('button', { name: 'Later' });
  const prompted = await later.waitFor({ timeout: 10_000 }).then(
    () => true,
    () => false,
  );
  if (prompted) {
    // A tap while the sheet is still sliding in is lost, so tap until it is gone.
    await expect(async () => {
      if (await later.isVisible()) await later.tap();
      await expect(later).toBeHidden({ timeout: 2_000 });
    }).toPass({ timeout: 20_000 });
  }
  await expect(screen.getByText(/thumb\.png/)).toBeVisible({ timeout: 20_000 });

  // The list view draws icons only; thumbnails start at the grid view.
  await screen.getByRole('button', { name: 'Change view' }).tap();
  await shows(pink);

  await app.restart();
  await shows(pink);

  await upload(teal);
  await app.restart();
  await shows(teal);
  expect(await visible(pink)).toBe(0);
});
