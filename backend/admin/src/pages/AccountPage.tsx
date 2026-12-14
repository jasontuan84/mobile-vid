import { LockOutlined, MailOutlined, UserOutlined } from '@ant-design/icons';
import { type AdminUser, minPasswordLength } from '@mobilevid/shared';
import { useQueryClient } from '@tanstack/react-query';
import { Alert, App, Avatar, Button, Card, Flex, Form, Input, Tag, Typography } from 'antd';
import { useState } from 'react';
import { ApiError, api } from '../api.ts';
import { coral } from '../brand.ts';

const roleLabel = { owner: 'Chủ sở hữu', editor: 'Biên tập' } as const;

/** The signed-in admin's own name, email and password. */
export function AccountPage({ user }: { user: AdminUser }) {
  return (
    <div style={{ maxWidth: 640 }}>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Tài khoản
      </Typography.Title>
      <Flex vertical gap={16}>
        <ProfileCard user={user} />
        <PasswordCard />
      </Flex>
    </div>
  );
}

type ProfileValues = { name: string; email: string; currentPassword?: string };

function ProfileCard({ user }: { user: AdminUser }) {
  const qc = useQueryClient();
  const { message } = App.useApp();
  const [form] = Form.useForm<ProfileValues>();
  const [busy, setBusy] = useState(false);
  // Changing the email changes how you sign in, so it asks for the password.
  const email = Form.useWatch('email', form);
  const emailChanged = (email ?? user.email).trim().toLowerCase() !== user.email;

  return (
    <Card
      title={
        <Flex align="center" gap={12}>
          <Avatar size={40} style={{ background: coral }}>
            {(user.name || user.email)[0]?.toUpperCase()}
          </Avatar>
          <div>
            <div>{user.name || 'Hồ sơ'}</div>
            <Tag style={{ fontWeight: 400 }}>{roleLabel[user.role]}</Tag>
          </div>
        </Flex>
      }
    >
      <Form
        form={form}
        layout="vertical"
        requiredMark={false}
        initialValues={{ name: user.name, email: user.email }}
        onFinish={async (v) => {
          setBusy(true);
          try {
            const updated = await api.updateProfile({
              name: v.name ?? '',
              email: v.email.trim(),
              currentPassword: emailChanged ? v.currentPassword : undefined,
            });
            qc.setQueryData(['me'], updated);
            form.setFieldsValue({ currentPassword: undefined, email: updated.email });
            message.success(
              emailChanged ? 'Đã đổi email. Lần sau đăng nhập bằng email mới.' : 'Đã lưu hồ sơ',
            );
          } catch (e) {
            if (e instanceof ApiError && e.status === 403) {
              form.setFields([
                { name: 'currentPassword', errors: ['Mật khẩu hiện tại không đúng'] },
              ]);
            } else if (e instanceof ApiError && e.status === 409) {
              form.setFields([{ name: 'email', errors: ['Email này đã thuộc về admin khác'] }]);
            } else if (e instanceof ApiError && e.status === 429) {
              message.error('Nhập sai mật khẩu quá nhiều lần. Hãy thử lại sau 15 phút.');
            } else {
              message.error((e as Error).message);
            }
          } finally {
            setBusy(false);
          }
        }}
      >
        <Form.Item name="name" label="Tên hiển thị">
          <Input prefix={<UserOutlined />} maxLength={80} placeholder="Ví dụ: Tuấn" />
        </Form.Item>
        <Form.Item
          name="email"
          label="Email đăng nhập"
          rules={[{ required: true, type: 'email', message: 'Nhập email hợp lệ' }]}
        >
          <Input prefix={<MailOutlined />} autoComplete="email" />
        </Form.Item>
        {emailChanged && (
          <>
            <Alert
              type="info"
              showIcon
              style={{ marginBottom: 16 }}
              title="Email mới sẽ dùng để đăng nhập. Hãy nhập mật khẩu hiện tại để xác nhận."
            />
            <Form.Item
              name="currentPassword"
              label="Mật khẩu hiện tại"
              rules={[{ required: true, message: 'Nhập mật khẩu hiện tại' }]}
            >
              <Input.Password prefix={<LockOutlined />} autoComplete="current-password" />
            </Form.Item>
          </>
        )}
        <Button type="primary" htmlType="submit" loading={busy}>
          Lưu hồ sơ
        </Button>
      </Form>
    </Card>
  );
}

type PasswordValues = { currentPassword: string; newPassword: string; confirm: string };

function PasswordCard() {
  const { message } = App.useApp();
  const [form] = Form.useForm<PasswordValues>();
  const [busy, setBusy] = useState(false);
  return (
    <Card title="Đổi mật khẩu">
      <Form
        form={form}
        layout="vertical"
        requiredMark={false}
        onFinish={async (v) => {
          setBusy(true);
          try {
            await api.changePassword({
              currentPassword: v.currentPassword,
              newPassword: v.newPassword,
            });
            form.resetFields();
            message.success('Đã đổi mật khẩu. Các phiên đăng nhập khác đã bị đăng xuất.');
          } catch (e) {
            if (e instanceof ApiError && e.status === 403) {
              form.setFields([
                { name: 'currentPassword', errors: ['Mật khẩu hiện tại không đúng'] },
              ]);
            } else if (e instanceof ApiError && e.status === 400) {
              form.setFields([
                { name: 'newPassword', errors: ['Hãy chọn mật khẩu khác mật khẩu hiện tại'] },
              ]);
            } else if (e instanceof ApiError && e.status === 429) {
              message.error('Nhập sai mật khẩu quá nhiều lần. Hãy thử lại sau 15 phút.');
            } else {
              message.error((e as Error).message);
            }
          } finally {
            setBusy(false);
          }
        }}
      >
        <Form.Item
          name="currentPassword"
          label="Mật khẩu hiện tại"
          rules={[{ required: true, message: 'Nhập mật khẩu hiện tại' }]}
        >
          <Input.Password prefix={<LockOutlined />} autoComplete="current-password" />
        </Form.Item>
        <Form.Item
          name="newPassword"
          label="Mật khẩu mới"
          extra={`Ít nhất ${minPasswordLength} ký tự. Một cụm vài từ dễ nhớ mà khó đoán là tốt nhất.`}
          rules={[
            { required: true, message: 'Nhập mật khẩu mới' },
            { min: minPasswordLength, message: `Cần ít nhất ${minPasswordLength} ký tự` },
          ]}
          hasFeedback
        >
          <Input.Password prefix={<LockOutlined />} autoComplete="new-password" />
        </Form.Item>
        <Form.Item
          name="confirm"
          label="Nhập lại mật khẩu mới"
          dependencies={['newPassword']}
          hasFeedback
          rules={[
            { required: true, message: 'Nhập lại mật khẩu mới' },
            ({ getFieldValue }) => ({
              validator: (_, value) =>
                !value || value === getFieldValue('newPassword')
                  ? Promise.resolve()
                  : Promise.reject(new Error('Hai mật khẩu chưa khớp')),
            }),
          ]}
        >
          <Input.Password prefix={<LockOutlined />} autoComplete="new-password" />
        </Form.Item>
        <Button type="primary" htmlType="submit" loading={busy}>
          Đổi mật khẩu
        </Button>
      </Form>
    </Card>
  );
}
