import { DeleteOutlined, PlusOutlined } from '@ant-design/icons';
import type { TagWithCount } from '@mobilevid/shared';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import {
  App,
  Button,
  Card,
  ColorPicker,
  Flex,
  Input,
  Popconfirm,
  Space,
  Table,
  Tag,
  Typography,
} from 'antd';
import { useState } from 'react';
import { api } from '../api.ts';

const palette = ['#f07a68', '#f5b841', '#4fb3a9', '#6c8cf5', '#b07ce8', '#e86aa6', '#8c8c8c'];

export function TagsPage() {
  const qc = useQueryClient();
  const { message } = App.useApp();
  const tags = useQuery({ queryKey: ['tags'], queryFn: api.tags });
  const [name, setName] = useState('');

  const refresh = () => {
    qc.invalidateQueries({ queryKey: ['tags'] });
    qc.invalidateQueries({ queryKey: ['library'] });
  };
  const run = async (f: () => Promise<unknown>, ok?: string) => {
    try {
      await f();
      refresh();
      if (ok) message.success(ok);
    } catch (e) {
      message.error((e as Error).message);
    }
  };

  return (
    <>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Tags
      </Typography.Title>
      <Card>
        <Flex gap={8} style={{ marginBottom: 16, maxWidth: 420 }}>
          <Input
            placeholder="Tên tag mới"
            value={name}
            maxLength={40}
            onChange={(e) => setName(e.target.value)}
            onPressEnter={() =>
              name.trim() &&
              run(() => api.createTag({ name }).then(() => setName('')), 'Đã thêm tag')
            }
          />
          <Button
            type="primary"
            icon={<PlusOutlined />}
            disabled={!name.trim()}
            onClick={() =>
              run(() => api.createTag({ name }).then(() => setName('')), 'Đã thêm tag')
            }
          >
            Thêm
          </Button>
        </Flex>
        <Table<TagWithCount>
          rowKey="id"
          loading={tags.isLoading}
          dataSource={tags.data}
          pagination={false}
          columns={[
            {
              title: 'Tag',
              render: (_, t) => (
                <Typography.Text
                  editable={{
                    onChange: (v) =>
                      v.trim() &&
                      v !== t.name &&
                      run(() => api.updateTag(t.id, { name: v, color: t.color }), 'Đã đổi tên'),
                  }}
                >
                  {t.name}
                </Typography.Text>
              ),
            },
            {
              title: 'Hiển thị',
              width: 160,
              render: (_, t) => <Tag color={t.color ?? undefined}>{t.name}</Tag>,
            },
            {
              title: 'Màu',
              width: 90,
              render: (_, t) => (
                <ColorPicker
                  size="small"
                  allowClear
                  value={t.color}
                  presets={[{ label: 'Gợi ý', colors: palette }]}
                  onChangeComplete={(c) =>
                    run(() =>
                      api.updateTag(t.id, {
                        name: t.name,
                        color: c.cleared ? null : c.toHexString(),
                      }),
                    )
                  }
                  onClear={() => run(() => api.updateTag(t.id, { name: t.name, color: null }))}
                />
              ),
            },
            { title: 'Số item', dataIndex: 'count', width: 100, align: 'right' },
            {
              title: '',
              width: 60,
              render: (_, t) => (
                <Popconfirm
                  title={`Xóa tag "${t.name}"?`}
                  description={t.count ? `Tag sẽ được gỡ khỏi ${t.count} item.` : undefined}
                  okText="Xóa"
                  okButtonProps={{ danger: true }}
                  cancelText="Hủy"
                  onConfirm={() => run(() => api.deleteTag(t.id), 'Đã xóa tag')}
                >
                  <Button type="text" danger icon={<DeleteOutlined />} />
                </Popconfirm>
              ),
            },
          ]}
        />
        <Space style={{ marginTop: 8 }} />
      </Card>
    </>
  );
}
