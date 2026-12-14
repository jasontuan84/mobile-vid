import { useQuery } from '@tanstack/react-query';
import { Select, Tag } from 'antd';
import { api } from '../api.ts';

/** Picks tags by name; typing a new name creates it on save. */
export function TagSelect({
  value,
  onChange,
  placeholder = 'Thêm tag…',
  mode = 'tags',
  bySlug = false,
}: {
  value?: string[];
  onChange?: (v: string[]) => void;
  placeholder?: string;
  /** "multiple" only picks existing tags, as for a filter. */
  mode?: 'tags' | 'multiple';
  /** Values are slugs, not names. */
  bySlug?: boolean;
}) {
  const tags = useQuery({ queryKey: ['tags'], queryFn: api.tags });
  return (
    <Select
      mode={mode}
      allowClear
      value={value}
      onChange={onChange}
      placeholder={placeholder}
      tokenSeparators={[',']}
      style={{ minWidth: 200, width: '100%' }}
      options={(tags.data ?? []).map((t) => ({
        value: bySlug ? t.slug : t.name,
        label: t.name,
        color: t.color,
        count: t.count,
      }))}
      optionRender={(o) => (
        <span style={{ display: 'flex', justifyContent: 'space-between' }}>
          <span>{o.label}</span>
          <span style={{ opacity: 0.5 }}>{o.data.count}</span>
        </span>
      )}
      tagRender={(p) => {
        const t = tags.data?.find((x) => (bySlug ? x.slug : x.name) === p.value);
        return (
          <Tag
            color={t?.color ?? undefined}
            closable={p.closable}
            onClose={p.onClose}
            style={{ marginInlineEnd: 4 }}
          >
            {p.label}
          </Tag>
        );
      }}
    />
  );
}
