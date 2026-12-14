import type {
  AdminMedia,
  AdminMediaListQuery,
  AdminUser,
  BulkAction,
  MediaUpdate,
  Page,
  PasswordChange,
  ProfileUpdate,
  TagInput,
  TagWithCount,
} from '@mobilevid/shared';

export class ApiError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

async function call<T>(method: string, path: string, body?: unknown): Promise<T> {
  const init: RequestInit = { method, credentials: 'same-origin', headers: {} };
  if (body instanceof FormData) init.body = body;
  else if (body !== undefined) {
    init.body = JSON.stringify(body);
    init.headers = { 'content-type': 'application/json' };
  }
  const res = await fetch(`/api/v1${path}`, init);
  const data = res.headers.get('content-type')?.includes('json') ? await res.json() : null;
  if (!res.ok) {
    if (res.status === 401 && !path.startsWith('/admin/auth/login')) {
      window.dispatchEvent(new Event('mv:signed-out'));
    }
    throw new ApiError(res.status, data?.error ?? res.statusText);
  }
  return data as T;
}

const query = (q: Record<string, unknown>) => {
  const p = new URLSearchParams();
  for (const [k, v] of Object.entries(q)) {
    if (v === undefined || v === null || v === '') continue;
    p.set(k, Array.isArray(v) ? v.join(',') : String(v));
  }
  const s = p.toString();
  return s ? `?${s}` : '';
};

export const api = {
  login: (email: string, password: string) =>
    call<AdminUser>('POST', '/admin/auth/login', { email, password }),
  logout: () => call('POST', '/admin/auth/logout'),
  me: () => call<AdminUser>('GET', '/admin/auth/me'),
  updateProfile: (body: ProfileUpdate) => call<AdminUser>('PATCH', '/admin/auth/me', body),
  changePassword: (body: PasswordChange) => call('POST', '/admin/auth/password', body),

  media: (q: Omit<AdminMediaListQuery, 'tags'> & { tags?: string[] }) =>
    call<Page<AdminMedia>>('GET', `/admin/media${query(q)}`),
  item: (id: string) => call<AdminMedia>('GET', `/admin/media/${id}`),
  update: (id: string, body: MediaUpdate) => call<AdminMedia>('PATCH', `/admin/media/${id}`, body),
  remove: (id: string) => call('DELETE', `/admin/media/${id}`),
  reprocess: (id: string) => call<AdminMedia>('POST', `/admin/media/${id}/reprocess`),
  coverFromFrame: (id: string, frameId: number) =>
    call<AdminMedia>('PUT', `/admin/media/${id}/cover`, { frameId }),
  coverFromFile: (id: string, file: File) => {
    const form = new FormData();
    form.append('file', file);
    return call<AdminMedia>('POST', `/admin/media/${id}/cover`, form);
  },
  bulk: (action: BulkAction) => call('POST', '/admin/media/bulk', action),

  tags: () => call<TagWithCount[]>('GET', '/admin/tags'),
  createTag: (body: TagInput) => call('POST', '/admin/tags', body),
  updateTag: (id: number, body: TagInput) => call('PATCH', `/admin/tags/${id}`, body),
  deleteTag: (id: number) => call('DELETE', `/admin/tags/${id}`),
};

export const uploadEndpoint = '/api/v1/admin/uploads';
