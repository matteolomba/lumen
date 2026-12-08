<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import type { ThreadStatus, UploadComponentStatus } from '../utils/UploadManager'
import { formatThreadMessage } from '../utils/statusTranslation'

const { t } = useI18n()

const props = defineProps<{
  thread: ThreadStatus
}>()

const statusConfig = computed(() => {
  switch (props.thread.Status) {
    case 'error':
      return {
        color: 'text-[var(--md-sys-color-on-error-container)]',
        bg: 'bg-[var(--md-sys-color-error-container)]',
        label: t('thread.error'),
      }
    case 'completed':
      return {
        color: 'text-[var(--md-sys-color-on-tertiary-container)]',
        bg: 'bg-[var(--md-sys-color-tertiary-container)]',
        label: t('thread.done'),
      }
    case 'skipped':
      return {
        color: 'text-[var(--md-sys-color-on-surface-variant)]',
        bg: 'bg-[var(--md-sys-color-surface-container-highest)]',
        label: t('thread.skipped'),
      }
    case 'uploading':
      if (props.thread.Attempt > 1) {
        return {
          color: 'text-[var(--md-sys-color-on-secondary-container)]',
          bg: 'bg-[var(--md-sys-color-secondary-container)]',
          label: t('thread.retry', { attempt: props.thread.Attempt - 1 }),
        }
      }
      return {
        color: 'text-[var(--md-sys-color-on-primary-container)]',
        bg: 'bg-[var(--md-sys-color-primary-container)]',
        label: t('thread.backingUp'),
      }
    case 'hashing':
      return {
        color: 'text-[var(--md-sys-color-on-secondary-container)]',
        bg: 'bg-[var(--md-sys-color-secondary-container)]',
        label: t('thread.hashing'),
      }
    case 'checking':
      return {
        color: 'text-[var(--md-sys-color-on-surface-variant)]',
        bg: 'bg-[var(--md-sys-color-surface-container-high)]',
        label: t('thread.checking'),
      }
    case 'finalizing':
      return {
        color: 'text-[var(--md-sys-color-on-tertiary-container)]',
        bg: 'bg-[var(--md-sys-color-tertiary-container)]',
        label: t('thread.finalizing'),
      }
    default:
      return {
        color: 'text-[var(--md-sys-color-on-surface-variant)]',
        bg: 'bg-[var(--md-sys-color-surface-container-high)]',
        label: props.thread.Status,
      }
  }
})

const uploadPercent = computed(() => {
  if (props.thread.Status !== 'uploading' || !props.thread.BytesTotal) {
    return null
  }
  return Math.round((props.thread.BytesUploaded / props.thread.BytesTotal) * 100)
})

function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B'
  const k = 1024
  const sizes = ['B', 'KB', 'MB', 'GB', 'TB']
  const i = Math.min(sizes.length - 1, Math.floor(Math.log(bytes) / Math.log(k)))
  return parseFloat((bytes / Math.pow(k, i)).toFixed(1)) + ' ' + sizes[i]
}

const fileSizeDisplay = computed(() => {
  if (props.thread.Status !== 'uploading' || !props.thread.BytesTotal) {
    return null
  }
  return `${formatBytes(props.thread.BytesUploaded)} / ${formatBytes(props.thread.BytesTotal)}`
})

const statusMessage = computed(() => formatThreadMessage((props.thread.Message || '').replace(/^Error:\s*/, ''), t))

function componentPercent(component: UploadComponentStatus): number {
  if (component.Status === 'skipped' || component.Status === 'completed') {
    return 100
  }
  if (!component.BytesTotal) {
    return 0
  }
  return Math.round((component.BytesUploaded / component.BytesTotal) * 100)
}

function componentLabel(component: UploadComponentStatus): string {
  switch (component.Status) {
    case 'uploading':
      return t('thread.backingUp')
    case 'completed':
      return t('thread.done')
    case 'skipped':
      return t('thread.skipped')
    case 'hashing':
      return t('thread.hashing')
    case 'checking':
      return t('thread.checking')
    default:
      return t('thread.pending')
  }
}
</script>

<template>
  <div class="flex flex-col gap-2 rounded-[20px] border border-[var(--md-sys-color-outline-variant)]/40 bg-[var(--md-sys-color-surface-container)] p-3.5 shadow-xs transition-colors select-none">
    <div class="flex items-center justify-between gap-2">
      <span class="rounded-full bg-[var(--md-sys-color-surface-container-high)] px-2 py-0.5 m3-label-small text-[var(--md-sys-color-on-surface-variant)]">
        {{ t('thread.worker', { id: thread.WorkerID }) }}
      </span>
      <span
        class="inline-flex items-center rounded-full px-2.5 py-0.5 m3-label-small"
        :class="[statusConfig.bg, statusConfig.color]"
      >
        {{ statusConfig.label }}
      </span>
    </div>

    <div class="flex flex-col gap-0.5 min-w-0">
      <span
        class="truncate m3-title-medium text-[var(--md-sys-color-on-surface)]"
        :title="thread.FileName || thread.FilePath"
      >
        {{ thread.FileName || t('thread.processing') }}
      </span>
      <span
        v-if="statusMessage"
        class="truncate m3-body-medium text-[var(--md-sys-color-on-surface-variant)]"
      >
        {{ statusMessage }}
      </span>
    </div>

    <div
      v-if="thread.Components?.length"
      class="flex flex-col gap-2 rounded-[16px] border border-[var(--md-sys-color-outline-variant)]/30 bg-[var(--md-sys-color-surface-container-high)]/60 p-3"
    >
      <div
        v-for="component in thread.Components"
        :key="component.FilePath"
        class="flex flex-col gap-1"
      >
        <div class="flex items-center justify-between gap-2 m3-label-medium">
          <span
            class="truncate text-[var(--md-sys-color-on-surface)]"
            :title="component.FilePath"
          >
            {{ component.FileName }}
          </span>
          <span class="shrink-0 text-[var(--md-sys-color-on-surface-variant)]">
            {{ componentLabel(component) }}
          </span>
        </div>
        <div class="relative h-1.5 w-full overflow-hidden rounded-full bg-[var(--md-sys-color-surface-container-highest)]">
          <div
            class="h-full rounded-full bg-[var(--md-sys-color-primary)] transition-[width] duration-200"
            :style="{ width: `${componentPercent(component)}%` }"
          />
        </div>
        <div class="flex items-center justify-between m3-body-medium text-[var(--md-sys-color-on-surface-variant)]">
          <span>{{ formatBytes(component.BytesUploaded) }} / {{ formatBytes(component.BytesTotal) }}</span>
          <span class="tabular-nums">{{ componentPercent(component) }}%</span>
        </div>
      </div>
    </div>
    <!-- Mini Progress for thread -->
    <div
      v-else-if="uploadPercent !== null"
      class="flex flex-col gap-1 pt-0.5"
    >
      <div class="relative h-1.5 w-full overflow-hidden rounded-full bg-[var(--md-sys-color-surface-container-highest)]">
        <div
          class="h-full rounded-full bg-[var(--md-sys-color-primary)] transition-[width] duration-200"
          :style="{ width: `${uploadPercent}%` }"
        />
      </div>
      <div class="flex items-center justify-between m3-body-medium text-[var(--md-sys-color-on-surface-variant)]">
        <span>{{ fileSizeDisplay }}</span>
        <span class="tabular-nums">{{ uploadPercent }}%</span>
      </div>
    </div>
  </div>
</template>
