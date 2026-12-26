export type Channel = "whatsapp" | "sms";

/** One way to deliver a message. Real providers arrive before launch (ROADMAP Phase 11). */
export interface MessageProvider {
  readonly channel: Channel;
  /** Throws if the message wasn't accepted. Stops when the signal aborts. */
  send(phone: string, message: string, signal: AbortSignal): Promise<void>;
}

/**
 * Tries each provider in order, and returns the channels that failed on the way.
 * Error details are dropped because provider errors often repeat the phone number.
 */
export async function deliver(
  providers: readonly MessageProvider[],
  phone: string,
  message: string,
  timeoutMs: number,
): Promise<{ delivered: boolean; failed: Channel[] }> {
  const failed: Channel[] = [];
  for (const provider of providers) {
    try {
      await provider.send(phone, message, AbortSignal.timeout(timeoutMs));
      return { delivered: true, failed };
    } catch {
      failed.push(provider.channel);
    }
  }
  return { delivered: false, failed };
}
