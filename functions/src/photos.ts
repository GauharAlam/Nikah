// The photos other members see. What a member uploads is never shown as it is:
// a camera hides where and when a photo was taken inside the file, often the
// member's home. Every shown copy is made new here, without any of that.
//
// Also the blurred copies, for members who mask their profile. Made on the
// server, so a clear photo never reaches someone who is not matched.
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError } from 'firebase-functions/v2/https';
import sharp from 'sharp';

/** The longest side of a shown photo: sharp on a phone, and about a third of the download. */
export const SHOWN_SIDE = 1440;
/** The app sends photos 1600 wide. A far larger one is only an attempt to use up memory. */
const MAX_PIXELS = 25_000_000;
/** A photo never changes under its name, so a phone may keep it for a week. */
const KEEP = 'private, max-age=604800';

const open = (bytes: Buffer) => sharp(bytes, { limitInputPixels: MAX_PIXELS });

/** A copy that is safe to show: the right way up, phone sized, and with nothing hidden inside. */
export async function shareable(bytes: Buffer): Promise<Buffer> {
  // sharp writes no location, time, camera or thumbnail unless it is asked to.
  return open(bytes).rotate()
    .resize({ width: SHOWN_SIDE, height: SHOWN_SIDE, fit: 'inside', withoutEnlargement: true })
    .jpeg({ quality: 80, mozjpeg: true }).toBuffer();
}

const shown = { contentType: 'image/jpeg', resumable: false, metadata: { cacheControl: KEEP, metadata: { clean: '1' } } };

/** Puts a clean copy of the upload [from] at [to], where members can be given links to it. */
export async function publishCopy(from: string, to: string): Promise<string> {
  const bucket = getStorage().bucket();
  const [bytes] = await bucket.file(from).download();
  const copy = await shareable(bytes).catch(() => {
    // Never the original instead: it may say where they live.
    throw new HttpsError('failed-precondition', 'One of the photos cannot be opened. Please ask for another one.');
  });
  await bucket.file(to).save(copy, shown);
  return to;
}

/** Where the blurred copy of a published photo lives, next to it. */
export const blurPathOf = (path: string): string => path.replace(/\.jpg$/, '') + '-blur.jpg';

/** A copy too blurred to recognise anyone: shrunk to a few pixels, then softened back up. */
export async function blurred(bytes: Buffer): Promise<Buffer> {
  const tiny = await open(bytes).rotate().resize({ width: 24 }).toBuffer();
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
      await target.save(await blurred(bytes), shown);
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

/**
 * Photos published before 29 December 2026 are exact copies of what was
 * uploaded, so some may still say where they were taken. Goes through them
 * once, [max] at a time, and makes each one clean. `config/upkeep` remembers
 * how far it got, and once all are done this only reads that.
 */
export async function cleanOldPhotos(max = 40): Promise<number> {
  const ref = getFirestore().doc('config/upkeep');
  const state = (await ref.get()).data();
  if (state?.photosClean === true) return 0;
  const page = await getStorage().bucket().getFiles({
    prefix: 'published/', maxResults: max, autoPaginate: false, ...(state?.photosPage ? { pageToken: state.photosPage } : {}),
  });
  const files = page[0];
  const next = page[1] as { pageToken?: string } | null;
  let cleaned = 0;
  for (const file of files) {
    // Blurred copies were always made new.
    if (file.metadata.metadata?.clean === '1' || file.name.endsWith('-blur.jpg')) continue;
    try {
      const [bytes] = await file.download();
      // Only over the photo that was read: one deleted in the meantime must not come back.
      await file.save(await shareable(bytes), { ...shown, preconditionOpts: { ifGenerationMatch: file.metadata.generation } });
      cleaned++;
    } catch (e) {
      console.error('photo not cleaned', file.name, e);
    }
  }
  await ref.set(next?.pageToken
    ? { photosPage: next.pageToken } : { photosClean: true, photosPage: FieldValue.delete() }, { merge: true });
  return cleaned;
}
