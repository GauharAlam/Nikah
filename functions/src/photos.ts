// Blurred copies of published photos, for members who mask their profile.
// Made on the server, so a clear photo never reaches someone who is not matched.
import { getStorage } from 'firebase-admin/storage';
import sharp from 'sharp';

/** Where the blurred copy of a published photo lives, next to it. */
export const blurPathOf = (path: string): string => path.replace(/\.jpg$/, '') + '-blur.jpg';

/** A copy too blurred to recognise anyone: shrunk to a few pixels, then softened back up. */
export async function blurred(bytes: Buffer): Promise<Buffer> {
  const tiny = await sharp(bytes).rotate().resize({ width: 24 }).toBuffer();
  return sharp(tiny).resize({ width: 480 }).blur(8).jpeg({ quality: 70 }).toBuffer();
}

/**
 * Makes a blurred copy of each published photo that has none yet, and returns
 * their paths in the same order. Safe to run again.
 */
export async function blurCopies(paths: string[]): Promise<string[]> {
  const bucket = getStorage().bucket();
  return Promise.all(paths.map(async (path) => {
    const target = bucket.file(blurPathOf(path));
    const [exists] = await target.exists();
    if (!exists) {
      const [bytes] = await bucket.file(path).download();
      await target.save(await blurred(bytes), { contentType: 'image/jpeg', resumable: false });
    }
    return target.name;
  }));
}

/** [blurCopies], or none when they cannot be made: a masked profile then shows no photo at all. */
export async function tryBlurCopies(uid: string, paths: string[]): Promise<string[]> {
  try {
    return await blurCopies(paths);
  } catch (e) {
    console.error('blur failed', uid, e);
    return [];
  }
}
