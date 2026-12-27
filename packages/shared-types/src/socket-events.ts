import type {
  UserRole,
  AreaProduccion,
  ZonaServicio,
  EstadoPedido,
  EstadoRequisicion,
  AreaSolicitante,
} from './enums';

// ── Canales ───────────────────────────────────────────────────────────────────
// Fuente de verdad del contrato de canales Socket.io.
// Antes de crear un canal nuevo: verificar topología en ARCHITECTURE.md §10.

export const CHANNELS = {
  COCINA: 'sala:cocina',
  COCINA_FRIA: 'sala:cocina:fria',
  COCINA_CALIENTE: 'sala:cocina:caliente',
  COCINA_AMEX: 'sala:cocina:amex',
  COCINA_PASTELERIA: 'sala:cocina:pasteleria',
  AMEX: 'sala:amex',
  SNACK: 'sala:snack',
  BUFFET: 'sala:buffet',
  ALMACEN: 'sala:almacen',
  ADMIN: 'sala:admin',
  BROADCAST_COCINA: 'sala:broadcast:cocina',
} as const;

export type Channel = (typeof CHANNELS)[keyof typeof CHANNELS];

// ── ACL de canales ────────────────────────────────────────────────────────────
// Roles que pueden unirse a cada canal. Un rol ausente = desconexión + audit_log.
export const CHANNEL_ACL: Record<Channel, UserRole[]> = {
  'sala:cocina': ['chef_cocina_fria', 'chef_cocina_caliente', 'sous_chef', 'admin', 'superuser'],
  'sala:cocina:fria': ['chef_cocina_fria', 'admin', 'superuser'],
  'sala:cocina:caliente': ['chef_cocina_caliente', 'admin', 'superuser'],
  'sala:cocina:amex': ['sous_chef', 'admin', 'superuser'],
  'sala:cocina:pasteleria': ['personal_pasteleria', 'admin', 'superuser'],
  'sala:amex': ['mesero_amex', 'admin', 'superuser'],
  'sala:snack': ['personal_snack', 'admin', 'superuser'],
  'sala:buffet': ['personal_buffet', 'admin', 'superuser'],
  'sala:almacen': ['personal_almacen', 'admin', 'superuser'],
  'sala:admin': ['admin', 'superuser'],
  'sala:broadcast:cocina': [
    'chef_cocina_fria',
    'chef_cocina_caliente',
    'sous_chef',
    'personal_pasteleria',
    'steward',
    'admin',
    'superuser',
  ],
};

// Canal de notificación de cada zona de servicio. Las zonas no se hablan
// entre sí — cada una recibe solo los eventos de sus propios pedidos.
export const ZONA_CHANNEL: Record<ZonaServicio, Channel> = {
  amex: CHANNELS.AMEX,
  snack: CHANNELS.SNACK,
  buffet: CHANNELS.BUFFET,
};

// Canal propio de cada área productiva. A diferencia de sala:cocina, solo lo
// integran los roles de esa área: es el destino de lo que concierne a una sola.
export const AREA_CHANNEL: Record<AreaProduccion, Channel> = {
  cocina: CHANNELS.COCINA, // legacy
  cocina_fria: CHANNELS.COCINA_FRIA,
  cocina_caliente: CHANNELS.COCINA_CALIENTE,
  amex: CHANNELS.COCINA_AMEX,
  pasteleria: CHANNELS.COCINA_PASTELERIA,
};

// ── Tipos de eventos ──────────────────────────────────────────────────────────

export interface PedidoCreadoEvent {
  type: 'PEDIDO_CREADO';
  payload: {
    pedidoId: string;
    tenantId: string;
    zona: ZonaServicio;
    numeroMesa?: string;
    items: Array<{ recetaId: string; cantidad: number; nombre: string }>;
    creadoPor: string;
    createdAt: string;
  };
}

export interface PedidoEstadoEvent {
  type: 'PEDIDO_ESTADO';
  payload: {
    pedidoId: string;
    tenantId: string;
    estadoAnterior: EstadoPedido;
    estadoNuevo: EstadoPedido;
    zona: ZonaServicio;
    updatedAt: string;
  };
}

export interface ItemEstadoEvent {
  type: 'ITEM_ESTADO';
  payload: {
    pedidoId: string;
    itemId: string;
    tenantId: string;
    area: string; // AreaProduccion del ítem
    estadoAnterior: 'pendiente' | 'en_preparacion' | 'listo';
    estadoNuevo: 'pendiente' | 'en_preparacion' | 'listo';
    updatedAt: string;
  };
}

export interface PedidoCocineroEvent {
  type: 'PEDIDO_COCINERO';
  payload: {
    pedidoId: string;
    tenantId: string;
    cocineroId: string;
    zona: ZonaServicio;
    updatedAt: string;
  };
}

export interface StockOutEvent {
  type: 'STOCK_OUT';
  payload: {
    insumoId: string;
    insumoNombre: string;
    tenantId: string;
    turnoId: string;
    idempotencyKey: string;
    reportadoPor: string;
    createdAt: string;
  };
}

export interface DespachoEvent {
  type: 'DESPACHO';
  payload: {
    despachoId: string;
    tenantId: string;
    recetaId: string;
    zona: ZonaServicio;
    cantidad: number;
    idempotencyKey: string;
    despachoPor: string;
    createdAt: string;
  };
}

export interface TurnoEvent {
  type: 'TURNO_EVENTO';
  payload: {
    turnoId: string;
    tenantId: string;
    nombre: string;
    accion: 'iniciado' | 'cerrado';
    responsableId: string;
    timestamp: string;
  };
}

export interface SolicitudPreparacionEvent {
  type: 'SOLICITUD_PREPARACION';
  payload: {
    solicitudId: string;
    tenantId: string;
    zona: ZonaServicio;
    solicitanteId: string;
    descripcion: string;
    createdAt: string;
  };
}

export interface AlertaEvent {
  type: 'ALERTA';
  payload: {
    alertaId: string;
    tenantId: string;
    tipo: 'stock_minimo' | 'vencimiento' | 'cambio_precio' | 'demora_amex' | 'requisicion_demora';
    severidad: 'info' | 'warning' | 'critical';
    titulo: string;
    mensaje: string;
    resourceId?: string;
    resourceTipo?: 'insumo' | 'lote' | 'pedido' | 'requisicion';
    createdAt: string;
  };
}

export interface RequisicionEstadoEvent {
  type: 'REQUISICION_ESTADO';
  payload: {
    requisicionId: string;
    tenantId: string;
    areaSolicitante: AreaSolicitante;
    estadoAnterior: EstadoRequisicion;
    estadoNuevo: EstadoRequisicion;
    updatedAt: string;
  };
}

export type SocketEvent =
  | PedidoCreadoEvent
  | PedidoEstadoEvent
  | ItemEstadoEvent
  | PedidoCocineroEvent
  | StockOutEvent
  | DespachoEvent
  | SolicitudPreparacionEvent
  | TurnoEvent
  | AlertaEvent
  | RequisicionEstadoEvent;

export type SocketEventType = SocketEvent['type'];
