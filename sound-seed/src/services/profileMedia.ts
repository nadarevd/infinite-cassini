import { supabase } from '@/supabase';

const PROFILE_MEDIA_BUCKET = 'profile-media';
const MAX_PROFILE_IMAGE_SIZE = 5 * 1024 * 1024;

const sanitizeFileName = (fileName: string) => {
  const sanitized = fileName
    .toLowerCase()
    .replace(/\.[^.]+$/, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');

  return sanitized || 'profile-image';
};

const resolveExtension = (file: File) => {
  const fromName = file.name.split('.').pop()?.toLowerCase();
  if (fromName) return fromName;

  if (file.type === 'image/png') return 'png';
  if (file.type === 'image/webp') return 'webp';
  if (file.type === 'image/gif') return 'gif';
  return 'jpg';
};

export const uploadProfileImage = async (params: {
  userId: string;
  file: File;
  kind: 'avatar' | 'banner';
}) => {
  if (!params.file.type.startsWith('image/')) {
    throw new Error('Choose an image file to continue.');
  }

  if (params.file.size > MAX_PROFILE_IMAGE_SIZE) {
    throw new Error('Choose an image under 5 MB.');
  }

  const extension = resolveExtension(params.file);
  const fileName = sanitizeFileName(params.file.name);
  const path = `${params.userId}/${params.kind}/${Date.now()}-${fileName}.${extension}`;

  const { error } = await supabase.storage.from(PROFILE_MEDIA_BUCKET).upload(path, params.file, {
    cacheControl: '3600',
    contentType: params.file.type,
    upsert: true,
  });

  if (error) {
    if (error.message.toLowerCase().includes('bucket')) {
      throw new Error('Profile media storage is not ready yet. Run the latest public profile SQL first.');
    }

    throw error;
  }

  const { data } = supabase.storage.from(PROFILE_MEDIA_BUCKET).getPublicUrl(path);
  return `${data.publicUrl}?v=${Date.now()}`;
};