import {
  AppstoreOutlined,
  CloudUploadOutlined,
  LogoutOutlined,
  MoonOutlined,
  SunOutlined,
  TagsOutlined,
  UserOutlined,
} from '@ant-design/icons';
import type { AdminUser } from '@mobilevid/shared';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Avatar, Button, Dropdown, Layout, Menu, Spin, Tooltip, Typography, theme } from 'antd';
import { useEffect } from 'react';
import { Navigate, Route, Routes, useLocation, useNavigate } from 'react-router';
import { ApiError, api } from './api.ts';
import { coral } from './brand.ts';
import { AccountPage } from './pages/AccountPage.tsx';
import { LibraryPage } from './pages/LibraryPage.tsx';
import { LoginPage } from './pages/LoginPage.tsx';
import { TagsPage } from './pages/TagsPage.tsx';
import { UploadPage } from './pages/UploadPage.tsx';

type Props = { dark: boolean; onToggleDark: () => void };

export function App({ dark, onToggleDark }: Props) {
  const qc = useQueryClient();
  const me = useQuery({
    queryKey: ['me'],
    queryFn: () =>
      api.me().catch((e) => {
        if (e instanceof ApiError && e.status === 401) return null;
        throw e;
      }),
  });

  useEffect(() => {
    const out = () => qc.setQueryData(['me'], null);
    window.addEventListener('mv:signed-out', out);
    return () => window.removeEventListener('mv:signed-out', out);
  }, [qc]);

  if (me.isLoading) {
    return <Spin size="large" style={{ display: 'block', marginTop: '40vh' }} />;
  }
  if (!me.data) return <LoginPage onSignedIn={(u) => qc.setQueryData(['me'], u)} />;

  return (
    <Shell user={me.data} dark={dark} onToggleDark={onToggleDark}>
      <Routes>
        <Route path="/" element={<LibraryPage />} />
        <Route path="/upload" element={<UploadPage />} />
        <Route path="/tags" element={<TagsPage />} />
        <Route path="/account" element={<AccountPage user={me.data} />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </Shell>
  );
}

function Shell({
  user,
  dark,
  onToggleDark,
  children,
}: {
  user: AdminUser;
  dark: boolean;
  onToggleDark: () => void;
  children: React.ReactNode;
}) {
  const { token } = theme.useToken();
  const navigate = useNavigate();
  const location = useLocation();
  const qc = useQueryClient();
  const path = location.pathname;
  const selected = path.startsWith('/upload')
    ? 'upload'
    : path.startsWith('/tags')
      ? 'tags'
      : path.startsWith('/account')
        ? 'account'
        : 'library';
  return (
    <Layout style={{ minHeight: '100vh' }}>
      <Layout.Sider
        breakpoint="lg"
        collapsedWidth={64}
        width={220}
        theme={dark ? 'dark' : 'light'}
        style={{ borderRight: `1px solid ${token.colorBorderSecondary}` }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 10, padding: '20px 20px 16px' }}>
          <div
            style={{
              width: 28,
              height: 28,
              borderRadius: 8,
              background: coral,
              color: '#fff',
              display: 'grid',
              placeItems: 'center',
              fontWeight: 800,
            }}
          >
            M
          </div>
          <Typography.Text strong style={{ fontSize: 15, whiteSpace: 'nowrap' }}>
            MobileVID Library
          </Typography.Text>
        </div>
        <Menu
          mode="inline"
          theme={dark ? 'dark' : 'light'}
          selectedKeys={[selected]}
          style={{ borderInlineEnd: 0 }}
          onClick={(e) => navigate(e.key === 'library' ? '/' : `/${e.key}`)}
          items={[
            { key: 'library', icon: <AppstoreOutlined />, label: 'Thư viện' },
            { key: 'upload', icon: <CloudUploadOutlined />, label: 'Tải lên' },
            { key: 'tags', icon: <TagsOutlined />, label: 'Tags' },
          ]}
        />
      </Layout.Sider>
      <Layout>
        <Layout.Header
          style={{
            background: token.colorBgContainer,
            borderBottom: `1px solid ${token.colorBorderSecondary}`,
            padding: '0 24px',
            display: 'flex',
            justifyContent: 'flex-end',
            alignItems: 'center',
            gap: 8,
          }}
        >
          <Tooltip title={dark ? 'Giao diện sáng' : 'Giao diện tối'}>
            <Button
              type="text"
              icon={dark ? <SunOutlined /> : <MoonOutlined />}
              onClick={onToggleDark}
            />
          </Tooltip>
          <Dropdown
            menu={{
              items: [
                {
                  key: 'who',
                  type: 'group',
                  label: user.name ? `${user.name} · ${user.email}` : user.email,
                },
                { key: 'account', icon: <UserOutlined />, label: 'Tài khoản' },
                { type: 'divider' },
                { key: 'logout', icon: <LogoutOutlined />, label: 'Đăng xuất', danger: true },
              ],
              onClick: async ({ key }) => {
                if (key === 'account') return navigate('/account');
                await api.logout();
                qc.setQueryData(['me'], null);
              },
            }}
          >
            <Button type="text" style={{ height: 40 }}>
              <Avatar size="small" style={{ background: coral }}>
                {(user.name || user.email)[0]?.toUpperCase()}
              </Avatar>
              {user.name || user.email}
            </Button>
          </Dropdown>
        </Layout.Header>
        <Layout.Content style={{ padding: 24 }}>{children}</Layout.Content>
      </Layout>
    </Layout>
  );
}
