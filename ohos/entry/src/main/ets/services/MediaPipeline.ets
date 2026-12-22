import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  MEDIA_MAX_BYTES,
  MEDIA_MAX_EDGE,
  MEDIA_WEBP_QUALITY,
  MediaUploadResult
} from '../model/Types';
import { apiClient } from './ApiClient';
import { AppStorageService } from '../storage/AppStorageService';

function fileNameFromUri(uri: string): string {
  const parts = uri.split('/');
  const tail = parts.length > 0 ? parts[parts.length - 1] : 'image.webp';
  const clean = tail.split('?')[0];
  return clean.length > 0 ? clean : 'image.webp';
}

function webpFileName(name: string): string {
  const dot = name.lastIndexOf('.');
  const base = dot > 0 ? name.slice(0, dot) : name;
  return `${base.length > 0 ? base : 'image'}.webp`;
}

function isGifHeader(bytes: Uint8Array): boolean {
  if (bytes.length < 6) {
    return false;
  }
  return bytes[0] === 0x47 && bytes[1] === 0x49 && bytes[2] === 0x46 && bytes[3] === 0x38;
}

function isWebpHeader(bytes: Uint8Array): boolean {
  if (bytes.length < 12) {
    return false;
  }
  return (
    bytes[0] === 0x52 && bytes[1] === 0x49 && bytes[2] === 0x46 && bytes[3] === 0x46 &&
    bytes[8] === 0x57 && bytes[9] === 0x45 && bytes[10] === 0x42 && bytes[11] === 0x50
  );
}

export class MediaPipeline {
  static async pickImages(maxCount: number): Promise<string[]> {
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = maxCount;
    const picker = new photoAccessHelper.PhotoViewPicker();
    try {
      const result = await picker.select(options);
      return result && result.photoUris ? result.photoUris : [];
    } catch (error) {
      const err = error as BusinessError;
      throw new Error(`打开相册失败：${err.message ?? err.code}`);
    }
  }

  static async prepareForUpload(uri: string): Promise<MediaUploadResult> {
    const originalName = fileNameFromUri(uri);
    const lowerName = originalName.toLowerCase();
    let file: fs.File | null = null;
    let imageSource: image.ImageSource | null = null;
    let pixelMap: image.PixelMap | null = null;
    let packer: image.ImagePacker | null = null;

    try {
      file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(file.fd);
      const rawBuf = new ArrayBuffer(stat.size);
      fs.readSync(file.fd, rawBuf);
      const rawBytes = new Uint8Array(rawBuf);

      // GIF：走服务端 img2webp 代理转为动态 WebP
      if (lowerName.endsWith('.gif') || isGifHeader(rawBytes)) {
        const converted = await apiClient.convertGifToWebp(rawBuf, originalName);
        if (!converted.ok || !converted.data) {
          throw new Error(converted.message ?? 'GIF 转码失败');
        }
        if (converted.data.byteLength > MEDIA_MAX_BYTES) {
          throw new Error('转码后动图超过 8MB 上限');
        }
        const gifRes: MediaUploadResult = {
          buffer: converted.data,
          filename: webpFileName(originalName),
          mime: 'image/webp',
          sizeBytes: converted.data.byteLength
        };
        return gifRes;
      }

      // 已经是合规 WebP 且 ≤ 8MB 时原样上传
      if (isWebpHeader(rawBytes) && rawBuf.byteLength <= MEDIA_MAX_BYTES) {
        const directRes: MediaUploadResult = {
          buffer: rawBuf,
          filename: webpFileName(originalName),
          mime: 'image/webp',
          sizeBytes: rawBuf.byteLength
        };
        return directRes;
      }

      // 其余位图（JPEG / PNG / HEIC 等）：解码、按长边 ≤2560 缩放、转码 WebP q85
      imageSource = image.createImageSource(rawBuf);
      const info = await imageSource.getImageInfo();
      const width = info.size.width;
      const height = info.size.height;
      const longEdge = Math.max(width, height);
      const scale = longEdge > MEDIA_MAX_EDGE ? MEDIA_MAX_EDGE / longEdge : 1;
      const targetWidth = Math.max(1, Math.round(width * scale));
      const targetHeight = Math.max(1, Math.round(height * scale));

      const decodeOpts: image.DecodingOptions = {
        desiredSize: { width: targetWidth, height: targetHeight }
      };
      pixelMap = await imageSource.createPixelMap(decodeOpts);
      packer = image.createImagePacker();
      const packOpts: image.PackingOption = {
        format: 'image/webp',
        quality: MEDIA_WEBP_QUALITY
      };
      const outBuf = await packer.packToData(pixelMap, packOpts);
      if (outBuf.byteLength === 0) {
        throw new Error('WebP 编码输出为空');
      }
      if (outBuf.byteLength > MEDIA_MAX_BYTES) {
        throw new Error('转码后图片仍超过 8MB 上限');
      }
      const res: MediaUploadResult = {
        buffer: outBuf,
        filename: webpFileName(originalName),
        mime: 'image/webp',
        sizeBytes: outBuf.byteLength
      };
      return res;
    } catch (error) {
      if (error instanceof Error && error.message.length > 0) {
        throw error;
      }
      const err = error as BusinessError;
      throw new Error(`图片处理失败：${err.message ?? err.code}`);
    } finally {
      if (packer) {
        packer.release();
      }
      if (pixelMap) {
        pixelMap.release();
      }
      if (imageSource) {
        imageSource.release();
      }
      if (file) {
        try {
          fs.closeSync(file);
        } catch {
          // 忽略关闭异常
        }
      }
    }
  }

  static getCacheSizeBytes(): number {
    const dir = AppStorageService.getCacheDir();
    if (dir.length === 0) {
      return 0;
    }
    try {
      let total = 0;
      const names = fs.listFileSync(dir);
      for (let i = 0; i < names.length; i++) {
        const path = `${dir}/${names[i]}`;
        try {
          const stat = fs.statSync(path);
          if (stat.isFile()) {
            total += stat.size;
          }
        } catch {
          // 跳过不可访问项
        }
      }
      return total;
    } catch {
      return 0;
    }
  }

  static clearCache(): void {
    const dir = AppStorageService.getCacheDir();
    if (dir.length === 0) {
      return;
    }
    try {
      const names = fs.listFileSync(dir);
      for (let i = 0; i < names.length; i++) {
        const path = `${dir}/${names[i]}`;
        try {
          const stat = fs.statSync(path);
          if (stat.isFile()) {
            fs.unlinkSync(path);
          }
        } catch {
          // 跳过系统占用文件
        }
      }
    } catch {
      // 忽略空目录异常
    }
  }

  static formatBytes(bytes: number): string {
    if (bytes < 1024) {
      return `${bytes} B`;
    }
    if (bytes < 1024 * 1024) {
      return `${(bytes / 1024).toFixed(1)} KB`;
    }
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  }
}
