import { LockOutlined, MailOutlined } from '@ant-design/icons';
import type { AdminUser } from '@mobilevid/shared';
import { Alert, Button, Card, Form, Input, Typography } from 'antd';
import { useState } from 'react';
import { api } from '../api.ts';
import { coral } from '../brand.ts';

export function LoginPage({ onSignedIn }: { onSignedIn: (u: AdminUser) => void }) {
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  return (
    <div style={{ minHeight: '100vh', display: 'grid', placeItems: 'center', padding: 16 }}>
      <Card style={{ width: 380 }}>
        <div style={{ textAlign: 'center', marginBottom: 24 }}>
          <div
            style={{
              width: 48,
              height: 48,
              borderRadius: 14,
              background: coral,
              color: '#fff',
              display: 'grid',
              placeItems: 'center',
              fontWeight: 800,
              fontSize: 22,
              margin: '0 auto 12px',
            }}
          >
            M
          </div>
          <Typography.Title level={4} style={{ margin: 0 }}>
            MobileVID Library
          </Typography.Title>
          <Typography.Text type="secondary">Đăng nhập để quản lý thư viện</Typography.Text>
        </div>
        {error && <Alert type="error" title={error} showIcon style={{ marginBottom: 16 }} />}
        <Form
          layout="vertical"
          requiredMark={false}
          onFinish={async (v: { email: string; password: string }) => {
            setBusy(true);
            setError(null);
            try {
              onSignedIn(await api.login(v.email, v.password));
            } catch {
              setError('Sai email hoặc mật khẩu');
            } finally {
              setBusy(false);
            }
          }}
        >
          <Form.Item
            name="email"
            rules={[{ required: true, type: 'email', message: 'Nhập email' }]}
          >
            <Input size="large" prefix={<MailOutlined />} placeholder="Email" autoFocus />
          </Form.Item>
          <Form.Item name="password" rules={[{ required: true, message: 'Nhập mật khẩu' }]}>
            <Input.Password size="large" prefix={<LockOutlined />} placeholder="Mật khẩu" />
          </Form.Item>
          <Button type="primary" htmlType="submit" size="large" block loading={busy}>
            Đăng nhập
          </Button>
        </Form>
      </Card>
    </div>
  );
}
