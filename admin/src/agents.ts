// Words and links for the Agents page: what we send to people who arrange
// marriages, first with the Google Form, then once they are added.
import { APP_SITE } from './qa';

/** The message that goes with the form, in the Hinglish most of them read. */
export function agentMessage(formUrl: string): string {
  return [
    'Assalamu alaikum,',
    'MyQalb ek Muslim nikah app hai. Hum rishte karwane wale logon ko apne saath jod rahe hain.',
    'Agar aap judna chahte hain, to ye chhota sa form bhar dijiye:',
    formUrl,
    'Form dekh kar hamari team aapko call karegi.',
    'Hum form me Aadhaar, OTP ya bank ki jaankari kabhi nahi maangte.',
    'MyQalb team',
  ].join('\n');
}

/** The message for someone who was just added as an agent. The app knows them by this number alone. */
export function agentInviteMessage(a: { name: string; phone: string }): string {
  return [
    `Assalamu alaikum ${a.name},`,
    'MyQalb team ne aapko agent bana diya hai.',
    `1. MyQalb app download karein: ${APP_SITE}`,
    `2. App me "Continue with phone number" chunein aur yahi number daalein: ${a.phone}. Google ya kisi aur number se aapka page nahi khulega.`,
    '3. Aapka apna page khud khul jayega. Wahan se logon ko jodein aur unhe link bhejein.',
    'Kisi ko jodne se pehle unse zaroor poochh lein.',
    'MyQalb team',
  ].join('\n');
}

/**
 * Opens WhatsApp with [message] ready to send. With no [phone] WhatsApp asks
 * whom to send it to. Null when the number is not an Indian mobile number.
 */
export function whatsappLink(message: string, phone = ''): string | null {
  const text = `text=${encodeURIComponent(message)}`;
  if (phone.trim() === '') return `https://wa.me/?${text}`;
  const number = /^(?:\+?91|0)?([6-9]\d{9})$/.exec(phone.replace(/[\s()-]/g, ''))?.[1];
  return number ? `https://wa.me/91${number}?${text}` : null;
}
