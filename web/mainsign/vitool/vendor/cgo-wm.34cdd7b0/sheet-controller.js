import { clamp } from './utils.js';

const STAGE_ORDER = ['collapsed', 'half', 'full'];

export function calculateSheetDetents({ viewportHeight, safeTop = 0, headerHeight = 64, footerHeight = 0, detents }) {
  const full = Math.max(0, safeTop);
  const usableBottom = Math.max(full + 80, viewportHeight - Math.max(0, footerHeight));
  const usableHeight = Math.max(80, usableBottom - full);
  const isCompact = usableHeight < 420;
  const minCanvasPeek = isCompact ? Math.min(96, Math.round(usableHeight * 0.22)) : 160;
  const rawHalf = Math.max(full + minCanvasPeek, Math.round(viewportHeight * 0.46));
  const minSheetHalfHeight = Math.min(usableHeight, Math.max(headerHeight + 96, 180));
  const maxHalfTop = Math.max(full, usableBottom - minSheetHalfHeight);
  const half = isCompact
    ? Math.max(full, Math.min(rawHalf, maxHalfTop, viewportHeight - 96))
    : Math.min(rawHalf, viewportHeight - 96);
  const collapsedGap = isCompact ? 48 : 72;
  const collapsed = Math.max(half + collapsedGap, usableBottom - Math.max(48, headerHeight));
  const maxCollapsed = Math.min(Math.max(full, usableBottom - 40), viewportHeight - 40);
  const all = { full, half, collapsed: Math.min(collapsed, maxCollapsed) };
  return Object.fromEntries((detents || STAGE_ORDER).map((stage) => [stage, all[stage]]));
}

export function chooseSheetDetent({ current, startTop, endTop, velocity = 0, detents }) {
  const available = STAGE_ORDER.filter((stage) => Number.isFinite(detents[stage]));
  if (!available.length) return null;
  const currentIndex = Math.max(0, available.indexOf(current));
  const delta = endTop - startTop;
  const fast = Math.abs(velocity) >= 1.8;
  if (fast) return velocity < 0 ? available[available.length - 1] : available[0];
  if (Math.abs(delta) < 8) return current;

  const stepIndex = clamp(currentIndex + (delta < 0 ? 1 : -1), 0, available.length - 1);
  // 慢速拖过中间档位并越过下一档中点时，直接吸附到更远的目标档位
  let targetIndex = stepIndex;
  const dir = delta < 0 ? 1 : -1;
  for (let idx = stepIndex + dir; idx >= 0 && idx < available.length; idx += dir) {
    const prevTop = detents[available[targetIndex]];
    const nextTop = detents[available[idx]];
    const midpoint = (prevTop + nextTop) / 2;
    if ((dir > 0 && endTop <= midpoint) || (dir < 0 && endTop >= midpoint)) {
      targetIndex = idx;
    } else {
      break;
    }
  }
  return available[targetIndex];
}

export class SheetController {
  constructor(instance) {
    this.instance = instance;
    this.element = instance.element;
    this.dragging = false;
    this.pendingDrag = null;
    this.pointerId = null;
    this.captureTarget = null;
    this.currentTop = null;
    this.gestureStartY = 0;
    this.suppressClickUntil = 0;
    this.clickSuppressTimer = null;
    this.dragFromBar = false;
    this.pointerListenersAttached = false;
    this.raf = null;
    this.onViewportResize = this.onViewportResize.bind(this);
    this.onImmediatePointerDown = this.onImmediatePointerDown.bind(this);
    this.onBarPointerDown = this.onBarPointerDown.bind(this);
    this.onPointerMove = this.onPointerMove.bind(this);
    this.onPointerUp = this.onPointerUp.bind(this);
    this.onGrabberKeyDown = this.onGrabberKeyDown.bind(this);
    this.onCaptureClick = this.onCaptureClick.bind(this);
  }

  connect() {
    this.grabber = this.element.querySelector('.cgowm-grabber');
    this.handle = this.element.querySelector('.cgowm-titlebar-drag-handle');
    this.mobileBar = this.element.querySelector('.cgowm-mobile-dock-bar');
    this.handle?.addEventListener('pointerdown', this.onImmediatePointerDown);
    if (this.grabber && (!this.handle || !this.handle.contains?.(this.grabber))) {
      this.grabber.addEventListener('pointerdown', this.onImmediatePointerDown);
    }
    this.handle?.addEventListener('keydown', this.onGrabberKeyDown);
    if (this.mobileBar) {
      this.mobileBar.addEventListener('pointerdown', this.onBarPointerDown);
      this.mobileBar.addEventListener('click', this.onCaptureClick, true);
    }
    const viewport = this.instance.manager.windowRef.visualViewport;
    viewport?.addEventListener('resize', this.onViewportResize);
    viewport?.addEventListener('scroll', this.onViewportResize);
    this.recalculate();
    const initialDetent = this.element.dataset.ducking === 'true'
      ? 'collapsed'
      : (this.element.dataset.keyboardElevated === 'true' ? 'full' : this.instance.state.mobileDetent);
    this.apply(initialDetent, false);
  }

  disconnect() {
    this.handle?.removeEventListener('pointerdown', this.onImmediatePointerDown);
    if (this.grabber && (!this.handle || !this.handle.contains?.(this.grabber))) {
      this.grabber.removeEventListener('pointerdown', this.onImmediatePointerDown);
    }
    this.handle?.removeEventListener('keydown', this.onGrabberKeyDown);
    if (this.mobileBar) {
      this.mobileBar.removeEventListener('pointerdown', this.onBarPointerDown);
      this.mobileBar.removeEventListener('click', this.onCaptureClick, true);
    }
    this.pendingDrag = null;
    this.dragging = false;
    this.dragFromBar = false;
    this.pointerId = null;
    this.captureTarget = null;
    delete this.element.dataset.sheetDragging;
    this.removePointerListeners();
    const viewport = this.instance.manager.windowRef.visualViewport;
    viewport?.removeEventListener('resize', this.onViewportResize);
    viewport?.removeEventListener('scroll', this.onViewportResize);
    this.cancelAnimation();
    this.clearClickSuppression();
  }

  clearClickSuppression() {
    if (this.clickSuppressTimer) {
      this.instance.manager.windowRef.clearTimeout?.(this.clickSuppressTimer);
      this.clickSuppressTimer = null;
    }
    this.suppressClickUntil = 0;
  }

  cancelAnimation() {
    if (this.raf) {
      this.instance.manager.windowRef.cancelAnimationFrame?.(this.raf);
      this.raf = null;
    }
    delete this.element.dataset.sheetSettling;
  }

  getCurrentTop() {
    if (!this.detents) return 0;
    const values = Object.values(this.detents).filter(Number.isFinite);
    const minTop = values.length ? Math.min(...values) : 0;
    const maxTop = values.length ? Math.max(...values) : 0;
    const full = this.detents.full ?? 0;
    const win = this.instance.manager.windowRef;
    const rawInline = this.element.style.getPropertyValue('--cgowm-sheet-offset');
    let parsed = Number.parseFloat(rawInline);
    if (!Number.isFinite(parsed) && typeof win.getComputedStyle === 'function') {
      parsed = Number.parseFloat(win.getComputedStyle(this.element)?.getPropertyValue?.('--cgowm-sheet-offset'));
    }
    if (Number.isFinite(parsed)) {
      return clamp(full + parsed, minTop, maxTop);
    }
    return this.detents[this.instance.state.mobileDetent] ?? this.detents.half ?? minTop;
  }

  onViewportResize() {
    if (this.dragging) return;
    this.recalculate();
    const targetDetent = this.element.dataset.ducking === 'true'
      ? 'collapsed'
      : (this.element.dataset.keyboardElevated === 'true' ? 'full' : this.instance.state.mobileDetent);
    this.apply(targetDetent, false);
  }

  recalculate() {
    const win = this.instance.manager.windowRef;
    const doc = this.instance.manager.documentRef;
    const vv = win.visualViewport;
    const layoutHeight = win.innerHeight || doc?.documentElement?.clientHeight || 768;
    const viewportHeight = vv?.height || layoutHeight;
    const vvOffsetTop = Math.max(0, Math.round(vv?.offsetTop || 0));
    const keyboardBottomInset = Math.max(0, Math.round(layoutHeight - (viewportHeight + vvOffsetTop)));
    const isKeyboardOpen = Boolean(
      this.element.dataset.keyboardActive === 'true'
      || doc?.documentElement?.dataset?.mobileKeyboard === 'open'
      || keyboardBottomInset >= 100
    );
    const workArea = typeof this.instance.manager.getWorkArea === 'function'
      ? this.instance.manager.getWorkArea()
      : null;

    let headerHeight = Number(this.instance.config.mobileCollapsedHeaderHeight || 0);
    if (!headerHeight) {
      const titlebar = this.element.querySelector('.cgowm-titlebar');
      const elRect = this.element.getBoundingClientRect?.();
      const tbRect = titlebar?.getBoundingClientRect?.();
      if (tbRect && tbRect.height > 0 && elRect && tbRect.bottom > elRect.top) {
        headerHeight = Math.max(48, Math.round(tbRect.bottom - elRect.top));
      } else {
        const handleH = this.handle?.getBoundingClientRect?.().height || this.grabber?.getBoundingClientRect?.().height || 30;
        headerHeight = Math.max(48, Math.round(handleH + (tbRect?.height || 44)));
      }
    }

    const explicitSafeTop = this.instance.manager.host?.mobileSafeTop;
    const hasExplicitSafeTop = explicitSafeTop != null && explicitSafeTop !== '' && Number.isFinite(Number(explicitSafeTop));
    let safeTop = hasExplicitSafeTop
      ? Number(explicitSafeTop)
      : Math.max(0, Math.round(Number(workArea?.top || 0) - vvOffsetTop));
    if (!hasExplicitSafeTop && viewportHeight < 520) {
      safeTop = Math.min(safeTop, Math.max(0, Math.round(viewportHeight * 0.42)));
    }

    const explicitFooter = this.instance.config.mobileFooterHeight;
    const hasExplicitFooter = explicitFooter != null && explicitFooter !== '' && Number.isFinite(Number(explicitFooter));
    const footerHeight = hasExplicitFooter
      ? Number(explicitFooter)
      : (workArea ? Math.max(0, Math.round((workArea.viewportHeight || layoutHeight) - workArea.bottom)) : 0);
    const effectiveBottom = keyboardBottomInset + footerHeight;

    this.detents = calculateSheetDetents({
      viewportHeight,
      safeTop,
      headerHeight,
      footerHeight,
      detents: this.instance.config.mobileDetents,
    });
    this.element.style.setProperty('--cgowm-sheet-full-top', `${vvOffsetTop + (this.detents.full ?? 0)}px`);
    this.element.style.setProperty('--cgowm-sheet-bottom', `${effectiveBottom}px`);
    this.element.style.setProperty(
      '--cgowm-sheet-safe-bottom',
      effectiveBottom > 0 || isKeyboardOpen ? '0px' : 'var(--cwm-safe-bottom)'
    );
  }

  shouldAcceptPointerDown(event) {
    if (this.dragging || this.pendingDrag || !this.instance.config.mobileResizable) return false;
    if (event.isPrimary === false) return false;
    if ((event.pointerType === 'mouse' || event.pointerType == null) && event.button != null && event.button !== 0) {
      return false;
    }
    return true;
  }

  attachPointerListeners() {
    if (this.pointerListenersAttached) return;
    const doc = this.instance.manager.documentRef;
    doc.addEventListener('pointermove', this.onPointerMove, { passive: false });
    doc.addEventListener('pointerup', this.onPointerUp);
    doc.addEventListener('pointercancel', this.onPointerUp);
    this.pointerListenersAttached = true;
  }

  onImmediatePointerDown(event) {
    if (!this.shouldAcceptPointerDown(event)) return;
    this.clearClickSuppression();
    if (!this.element.classList.contains('cgowm-mobile-dock') && event.target?.closest?.('button, a, input, select, textarea')) {
      return;
    }
    event.preventDefault();
    this.dragFromBar = false;
    this.startDrag(event, event.currentTarget);
  }

  onBarPointerDown(event) {
    if (!this.shouldAcceptPointerDown(event)) return;
    this.clearClickSuppression();
    if (event.target?.closest?.('input, select, textarea')) return;
    this.pendingDrag = {
      pointerId: event.pointerId,
      startX: event.clientX,
      startY: event.clientY,
      timeStamp: Number.isFinite(event.timeStamp) ? event.timeStamp : 0,
      target: event.currentTarget,
    };
    this.attachPointerListeners();
  }

  startDrag(event, captureEl, { anchorY, gestureStartY, lastY, lastAt } = {}) {
    this.cancelAnimation();
    this.recalculate();
    this.dragging = true;
    this.pointerId = event.pointerId ?? null;
    this.captureTarget = captureEl || null;
    this.startTop = this.getCurrentTop();
    this.currentTop = this.startTop;
    this.startY = anchorY ?? event.clientY;
    this.gestureStartY = gestureStartY ?? event.clientY;
    this.lastY = lastY ?? event.clientY;
    this.lastAt = Number.isFinite(lastAt) ? lastAt : (Number.isFinite(event.timeStamp) ? event.timeStamp : 0);
    this.velocity = 0;
    this.element.dataset.sheetDragging = 'true';
    if (event.pointerId != null) {
      try {
        captureEl?.setPointerCapture?.(event.pointerId);
      } catch {
        // 忽略合成或未挂载指针的捕获异常
      }
    }
    this.attachPointerListeners();
  }

  onPointerMove(event) {
    if (this.pendingDrag) {
      if (this.pendingDrag.pointerId != null && event.pointerId != null && event.pointerId !== this.pendingDrag.pointerId) {
        return;
      }
      const dx = event.clientX - this.pendingDrag.startX;
      const dy = event.clientY - this.pendingDrag.startY;
      if (Math.abs(dx) >= 8 && Math.abs(dx) >= Math.abs(dy)) {
        this.pendingDrag = null;
        this.removePointerListeners();
        return;
      }
      if (Math.abs(dy) >= 8 && Math.abs(dy) > Math.abs(dx) * 1.15) {
        const pending = this.pendingDrag;
        this.pendingDrag = null;
        event.preventDefault();
        this.dragFromBar = true;
        this.startDrag(event, pending.target, {
          anchorY: pending.startY,
          gestureStartY: pending.startY,
          lastY: pending.startY,
          lastAt: pending.timeStamp,
        });
      } else {
        return;
      }
    }

    if (!this.dragging) return;
    if (this.pointerId != null && event.pointerId != null && event.pointerId !== this.pointerId) return;
    event.preventDefault();
    const now = Number.isFinite(event.timeStamp) ? event.timeStamp : 0;
    const elapsed = Math.max(1, now - this.lastAt);
    this.velocity = (event.clientY - this.lastY) / elapsed;
    this.lastY = event.clientY;
    this.lastAt = now;
    const values = Object.values(this.detents);
    const top = clamp(this.startTop + event.clientY - this.startY, Math.min(...values), Math.max(...values));
    this.currentTop = top;
    this.setTop(top);
    this.instance.manager.emitter.emit('detentChange', {
      key: this.instance.key,
      detent: this.instance.state.mobileDetent,
      dragging: true,
      top,
    });
  }

  onPointerUp(event) {
    if (this.pendingDrag) {
      if (this.pendingDrag.pointerId == null || event.pointerId == null || event.pointerId === this.pendingDrag.pointerId) {
        this.pendingDrag = null;
        this.removePointerListeners();
      }
      return;
    }

    if (!this.dragging) return;
    if (this.pointerId != null && event.pointerId != null && event.pointerId !== this.pointerId) return;

    const wasBarDrag = this.dragFromBar;
    const activePointerId = this.pointerId;
    const activeCaptureTarget = this.captureTarget;
    const isCancel = event.type === 'pointercancel';
    const upAt = Number.isFinite(event.timeStamp) ? event.timeStamp : 0;
    const effectiveVelocity = (isCancel || (upAt > 0 && this.lastAt > 0 && upAt - this.lastAt > 80)) ? 0 : this.velocity;

    const values = Object.values(this.detents);
    const clientY = Number.isFinite(event.clientY) ? event.clientY : this.lastY;
    const finalTop = this.currentTop ?? clamp(this.startTop + clientY - this.startY, Math.min(...values), Math.max(...values));

    this.dragging = false;
    this.dragFromBar = false;
    this.pointerId = null;
    this.captureTarget = null;
    this.currentTop = null;
    delete this.element.dataset.sheetDragging;
    if (activePointerId != null) {
      try {
        activeCaptureTarget?.releasePointerCapture?.(activePointerId);
      } catch {
        // 忽略已失效指针的释放异常
      }
    }
    this.removePointerListeners();

    if (wasBarDrag) {
      this.suppressClickUntil = Date.now() + 220;
      const win = this.instance.manager.windowRef;
      if (this.clickSuppressTimer) win.clearTimeout?.(this.clickSuppressTimer);
      this.clickSuppressTimer = win.setTimeout?.(() => {
        this.clickSuppressTimer = null;
        this.suppressClickUntil = 0;
      }, 240) || null;
    }

    if (isCancel && Math.abs(finalTop - this.startTop) < 8) {
      this.instance.setMobileDetent(this.instance.state.mobileDetent);
      return;
    }

    if (Math.abs(finalTop - this.startTop) >= 8 && this.element.dataset.keyboardElevated === 'true') {
      delete this.element.dataset.keyboardElevated;
      this.instance.keyboardElevated = false;
    }

    const next = chooseSheetDetent({
      current: this.instance.state.mobileDetent,
      startTop: this.startTop,
      endTop: finalTop,
      velocity: effectiveVelocity,
      detents: this.detents,
    });
    if (next) this.instance.setMobileDetent(next);
  }

  onCaptureClick(event) {
    if (this.suppressClickUntil <= Date.now()) return;
    this.clearClickSuppression();
    event.preventDefault();
    event.stopPropagation();
  }

  onGrabberKeyDown(event) {
    if (!this.instance.config.mobileResizable || !this.detents) return;
    const available = STAGE_ORDER.filter((stage) => Number.isFinite(this.detents[stage]));
    if (!available.length) return;
    const curIndex = Math.max(0, available.indexOf(this.instance.state.mobileDetent));
    let next = null;
    if (event.key === 'ArrowUp') next = available[clamp(curIndex + 1, 0, available.length - 1)];
    else if (event.key === 'ArrowDown') next = available[clamp(curIndex - 1, 0, available.length - 1)];
    else if (event.key === 'Home') next = available[available.length - 1];
    else if (event.key === 'End') next = available[0];
    if (!next) return;
    event.preventDefault();
    this.instance.setMobileDetent(next);
  }

  removePointerListeners() {
    if (!this.pointerListenersAttached) return;
    const doc = this.instance.manager.documentRef;
    doc.removeEventListener('pointermove', this.onPointerMove);
    doc.removeEventListener('pointerup', this.onPointerUp);
    doc.removeEventListener('pointercancel', this.onPointerUp);
    this.pointerListenersAttached = false;
  }

  setTop(top) {
    const full = this.detents.full ?? 0;
    this.element.style.setProperty('--cgowm-sheet-offset', `${top - full}px`);
  }

  apply(detent, animate = true) {
    if (!this.detents?.[detent] && this.detents?.[detent] !== 0) return false;
    this.cancelAnimation();
    const targetTop = this.detents[detent];
    const win = this.instance.manager.windowRef;
    if (!animate || win.matchMedia?.('(prefers-reduced-motion: reduce)').matches) {
      this.setTop(targetTop);
      return true;
    }
    const full = this.detents.full ?? 0;
    const computed = win.getComputedStyle(this.element);
    const startOffset = Number.parseFloat(computed.getPropertyValue('--cgowm-sheet-offset')) || 0;
    const targetOffset = targetTop - full;
    const duration = Math.min(360, Math.max(180, Math.abs(targetOffset - startOffset) * 0.75));
    const startedAt = win.performance.now();
    this.element.dataset.sheetSettling = 'true';

    const tick = (now) => {
      const progress = Math.min(1, (now - startedAt) / duration);
      const eased = 1 - Math.pow(1 - progress, 3);
      this.element.style.setProperty('--cgowm-sheet-offset', `${startOffset + (targetOffset - startOffset) * eased}px`);
      if (progress < 1) {
        this.raf = win.requestAnimationFrame(tick);
        return;
      }
      this.raf = null;
      delete this.element.dataset.sheetSettling;
    };
    this.raf = win.requestAnimationFrame(tick);
    return true;
  }
}
