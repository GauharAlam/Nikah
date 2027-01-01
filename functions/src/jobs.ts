// What happens by itself once a day. Google gives three scheduled jobs free
// and charges for every other one, so all of it is one job. The other two are
// `sendProfileOfDay` in the evening and `retryDeletions` every hour.
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { giveAgentPoints, tidyAgentReferrals } from './agents';
import { tidyChats } from './chats';
import { expireContactRequests } from './contacts';
import { expireProposals } from './proposals';
import { nudgeUnfinishedProfiles, remindClosingProposals, sendWeeklyDigest } from './suggestions';

/** Sunday in India at [now]. */
const isSunday = (now: Date): boolean => new Date(now.getTime() + 330 * 60000).getUTCDay() === 0;

/** Every part of the morning, in order. Each is safe to run twice. Returns the parts that failed. */
export async function runMorning(now: Date): Promise<string[]> {
  const parts: Record<string, () => Promise<unknown>> = {
    // Closing comes before reminding, so nobody is reminded of what just closed.
    expireProposals,
    expireContactRequests,
    tidyChats: () => tidyChats(now.getTime()),
    remindClosingProposals: () => remindClosingProposals(now),
    tidyAgentReferrals: () => tidyAgentReferrals(now),
    giveAgentPoints: () => giveAgentPoints(now),
    nudgeUnfinishedProfiles: () => nudgeUnfinishedProfiles(now),
    ...(isSunday(now) ? { sendWeeklyDigest: () => sendWeeklyDigest(now) } : {}),
  };
  const failed: string[] = [];
  for (const [name, run] of Object.entries(parts)) {
    // One part that fails never stops the others.
    await run().catch((e) => {
      console.error('morning job failed', name, e);
      failed.push(name);
    });
  }
  return failed;
}

/** At 11 in the morning, so what it tells people never wakes them. */
export const everyMorning = onSchedule({ schedule: '0 11 * * *', timeZone: 'Asia/Kolkata', timeoutSeconds: 540, memory: '512MiB' }, async () => {
  const failed = await runMorning(new Date());
  if (failed.length > 0) throw new Error(`Failed: ${failed.join(', ')}`);
});
