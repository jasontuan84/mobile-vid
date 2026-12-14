/** The app's coral, so the admin reads as part of MobileVID. */
export const coral = '#f07a68';

export const statusMeta = {
  processing: { color: 'processing', label: 'Đang xử lý' },
  draft: { color: 'default', label: 'Nháp' },
  published: { color: 'success', label: 'Đã publish' },
  failed: { color: 'error', label: 'Lỗi' },
} as const;
