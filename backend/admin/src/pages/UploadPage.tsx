import {
  CheckCircleFilled,
  CloseCircleFilled,
  CloudUploadOutlined,
  CustomerServiceOutlined,
  EditOutlined,
  LoadingOutlined,
  VideoCameraOutlined,
} from '@ant-design/icons';
import { useQueries, useQueryClient } from '@tanstack/react-query';
import { Button, Card, Empty, Flex, List, Progress, Typography, theme, Upload } from 'antd';
import { useRef, useState } from 'react';
import * as tus from 'tus-js-client';
import { api, uploadEndpoint } from '../api.ts';
import { MediaDrawer } from '../components/MediaDrawer.tsx';
import { formatBytes } from '../format.ts';

type Job = {
  key: string;
  file: File;
  progress: number;
  state: 'uploading' | 'done' | 'error' | 'cancelled';
  error?: string;
  /** The media id, once the upload ends. */
  id?: string;
  upload?: tus.Upload;
};

/**
 * Drop many files; each uploads resumably, then is processed. Once ready,
 * "Hoàn tất" opens it to set title, tags and cover.
 */
export function UploadPage() {
  const { token } = theme.useToken();
  const qc = useQueryClient();
  const [jobs, setJobs] = useState<Job[]>([]);
  const [open, setOpen] = useState<string | null>(null);
  const seq = useRef(0);

  const patch = (key: string, p: Partial<Job>) =>
    setJobs((js) => js.map((j) => (j.key === key ? { ...j, ...p } : j)));

  const start = (file: File) => {
    const key = `${++seq.current}`;
    const upload = new tus.Upload(file, {
      endpoint: uploadEndpoint,
      chunkSize: 16 * 1024 * 1024,
      retryDelays: [0, 1000, 3000, 5000, 10000],
      // Resumes a file dropped again after a refresh.
      storeFingerprintForResuming: true,
      removeFingerprintOnSuccess: true,
      metadata: { filename: file.name, filetype: file.type || guessType(file.name) },
      onProgress: (sent, total) => patch(key, { progress: Math.round((sent / total) * 100) }),
      onSuccess: () => {
        const id = upload.url?.split('/').pop();
        patch(key, { state: 'done', progress: 100, id });
        qc.invalidateQueries({ queryKey: ['library'] });
      },
      onError: (e) => {
        const body = (e as tus.DetailedError).originalResponse?.getBody();
        patch(key, { state: 'error', error: body || e.message });
      },
    });
    setJobs((js) => [{ key, file, progress: 0, state: 'uploading', upload }, ...js]);
    upload.findPreviousUploads().then((prev) => {
      if (prev[0]) upload.resumeFromPreviousUpload(prev[0]);
      upload.start();
    });
  };

  // Follows processing of finished uploads.
  const done = jobs.filter((j) => j.id);
  const statuses = useQueries({
    queries: done.map((j) => ({
      queryKey: ['media', j.id],
      queryFn: () => api.item(j.id as string),
      refetchInterval: (q: { state: { data?: { status: string } } }) =>
        q.state.data?.status === 'processing' ? 1500 : false,
    })),
  });
  const statusOf = (id?: string) => statuses[done.findIndex((j) => j.id === id)]?.data?.status;

  return (
    <>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Tải lên
      </Typography.Title>
      <Upload.Dragger
        multiple
        accept="video/*,audio/*"
        showUploadList={false}
        beforeUpload={(f) => {
          start(f);
          return false;
        }}
        style={{ padding: 24, background: token.colorBgContainer }}
      >
        <p className="ant-upload-drag-icon">
          <CloudUploadOutlined style={{ color: token.colorPrimary }} />
        </p>
        <p className="ant-upload-text">Kéo thả video hoặc âm thanh vào đây</p>
        <p className="ant-upload-hint">
          Chọn được nhiều file. Mạng chập chờn cũng không sao: upload sẽ tự tiếp tục từ chỗ dừng.
        </p>
      </Upload.Dragger>

      <Card style={{ marginTop: 16 }} title={jobs.length ? `${jobs.length} file` : undefined}>
        {jobs.length === 0 ? (
          <Empty description="Chưa có file nào" />
        ) : (
          <List
            dataSource={jobs}
            renderItem={(j) => {
              const processing =
                j.state === 'done' && statusOf(j.id) !== 'draft' && statusOf(j.id) !== 'published';
              const failed = statusOf(j.id) === 'failed';
              return (
                <List.Item
                  actions={[
                    j.state === 'uploading' && (
                      <Button
                        key="c"
                        size="small"
                        onClick={() => {
                          j.upload?.abort(true);
                          patch(j.key, { state: 'cancelled' });
                        }}
                      >
                        Hủy
                      </Button>
                    ),
                    j.id && !processing && !failed && (
                      <Button
                        key="o"
                        type="primary"
                        size="small"
                        icon={<EditOutlined />}
                        onClick={() => setOpen(j.id ?? null)}
                      >
                        Hoàn tất
                      </Button>
                    ),
                    failed && (
                      <Button key="f" size="small" danger onClick={() => setOpen(j.id ?? null)}>
                        Xem lỗi
                      </Button>
                    ),
                  ].filter(Boolean)}
                >
                  <List.Item.Meta
                    avatar={
                      (j.file.type || guessType(j.file.name)).startsWith('audio/') ? (
                        <CustomerServiceOutlined style={{ fontSize: 22 }} />
                      ) : (
                        <VideoCameraOutlined style={{ fontSize: 22 }} />
                      )
                    }
                    title={j.file.name}
                    description={
                      <Flex vertical gap={2}>
                        <span>
                          {formatBytes(j.file.size)} ·{' '}
                          {j.state === 'uploading' ? (
                            'Đang tải lên'
                          ) : j.state === 'cancelled' ? (
                            'Đã hủy'
                          ) : j.state === 'error' ? (
                            <Typography.Text type="danger">{j.error}</Typography.Text>
                          ) : failed ? (
                            <>
                              <CloseCircleFilled style={{ color: token.colorError }} /> Không xử lý
                              được
                            </>
                          ) : processing ? (
                            <>
                              <LoadingOutlined /> Đang xử lý
                            </>
                          ) : (
                            <>
                              <CheckCircleFilled style={{ color: token.colorSuccess }} /> Sẵn sàng,
                              đang là nháp
                            </>
                          )}
                        </span>
                        {j.state === 'uploading' && <Progress percent={j.progress} size="small" />}
                      </Flex>
                    }
                  />
                </List.Item>
              );
            }}
          />
        )}
      </Card>
      <MediaDrawer id={open} onClose={() => setOpen(null)} />
    </>
  );
}

/** Some systems give no type for .mkv, .m4a and the like. */
function guessType(name: string): string {
  const ext = name.split('.').pop()?.toLowerCase() ?? '';
  if (['mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg', 'opus'].includes(ext)) return `audio/${ext}`;
  return `video/${ext || 'mp4'}`;
}
