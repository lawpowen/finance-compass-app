import { createFinanceGateway, listenPrivate } from './codex-gateway.mjs';
import { agyHydrogenModelPattern, runAgyTurn } from './agy-turn.mjs';

if (import.meta.main) {
  process.umask(0o077);
  const model = process.env.FINANCE_AI_MODEL || 'gemini-4-hydrogen-low';
  if (!agyHydrogenModelPattern.test(model)) {
    throw new Error('Finance Antigravity gateway requires a gemini-4-hydrogen-* model');
  }
  const { server, stop } = createFinanceGateway({ model, runTurn: runAgyTurn });
  await listenPrivate(server, process.env.FINANCE_AGY_SOCKET);
  for (const sig of ['SIGINT', 'SIGTERM']) process.once(sig, () => { stop(); process.exit(0); });
}
