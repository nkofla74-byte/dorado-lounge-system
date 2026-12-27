import { AREA_CHANNEL, CHANNELS, ZONA_CHANNEL } from '@dorado/shared-types';
import type { AreaProduccion, Channel, ZonaServicio } from '@dorado/shared-types';

/**
 * Canales que deben enterarse de cualquier evento de un pedido: las cocinas que
 * lo producen y la zona que lo pidió.
 *
 * Fuente única para todos los emisores. Cada acción armaba su propia lista y
 * divergieron: el alta por QR no despertaba a AMEX ni a pastelería, y cancelar
 * un pedido no avisaba a esos dos KDS, que lo seguían cocinando.
 */
export function canalesDePedido(
  zona: ZonaServicio,
  areas: ReadonlyArray<AreaProduccion | null>,
): Channel[] {
  // Fría y caliente comparten sala:cocina; la cola AMEX es por zona, no por área.
  const canales = new Set<Channel>([CHANNELS.COCINA, ZONA_CHANNEL[zona]]);
  if (zona === 'amex' || areas.includes('amex')) canales.add(AREA_CHANNEL.amex);
  if (areas.includes('pasteleria')) canales.add(AREA_CHANNEL.pasteleria);
  return [...canales];
}
