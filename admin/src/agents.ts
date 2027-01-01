// Words and links for the Agents page: what we send to people who arrange
// marriages, so they can fill in the Google Form.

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
