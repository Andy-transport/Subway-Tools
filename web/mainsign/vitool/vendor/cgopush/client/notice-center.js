(function (global) {
    if (typeof window === 'undefined' || !global.CGoPush) return;

    // 不要把 CGoPush 快照成常量。React 版的桥接对象在 Provider 依赖变化时会被
    // 重建（每次重建都带一个空的监听表），持有旧引用会让通知中心从此收不到
    // 'change'，表现为「点了清除/已读，面板不刷新」。始终读 window 上的当前实例。
    const getPush = () => global.CGoPush;
    const tr = (key, fallback, vars) => {
        const i18n = global.CGoI18n;
        if (!i18n) return fallback;
        const value = i18n.t('push', key, vars);
        return value === `push.${key}` ? fallback : value;
    };
    const trNotice = (key, fallback, vars) => {
        const i18n = global.CGoI18n;
        if (!i18n) return fallback;
        const value = i18n.t('notice', key, vars);
        return value === `notice.${key}` ? fallback : value;
    };

    // 支持多容器：用 Set 存储所有已挂载的 DOM 节点
    const targetContainers = new Set();
    // 记录监听器注册到了「哪一个」桥接实例上
    let listenedPush = null;

    // 获取当前页面路径
    function getCurrentPath() {
        return window.location.pathname || '/';
    }

    // 判断通知是否与当前页面「匹配」（决定显示「已读」还是「忽略+查看」）
    function isPageMatch(item) {
        const path = getCurrentPath();
        const isMapPage = path === '/map' || path.startsWith('/map/');

        if (item.category === 'software') {
            return true;
        }
        if (item.category === 'operation') {
            return isMapPage;
        }
        return false;
    }

    // 根据规则构建标准 actions 数组（供 <cgo-notice-card> 消费）
    function buildActionsForItem(item) {
        // 推广内容：无任何按钮
        if (item.category === 'promotion') return [];

        // 系统消息：「忽略」+「查看」（跳转对话界面）
        if (item.category === 'system') {
            return [
                { label: tr('ignore', '忽略'), action: 'ignore', variant: 'ghost' },
                { label: tr('view', '查看'), action: 'view-system', variant: 'primary', url: item.targetUrl || '' }
            ];
        }

        // software / operation：按页面匹配决定
        if (isPageMatch(item)) {
            return [
                { label: tr('markRead', '已读'), action: 'read', variant: 'primary' }
            ];
        } else {
            // 获取「查看」目标路径
            let viewPath = '';
            if (item.targetUrl) {
                viewPath = item.targetUrl;
            } else if (item.category === 'software' && item.source === 'vi') {
                viewPath = '/vitool';
            } else {
                viewPath = '/map';
            }

            const actions = [
                { label: tr('ignore', '忽略'), action: 'ignore', variant: 'ghost' }
            ];
            if (viewPath) {
                actions.push({
                    label: tr('view', '查看'),
                    action: 'view-page',
                    variant: 'primary',
                    path: viewPath
                });
            }
            return actions;
        }
    }

    // 将单条 action 执行
    function handleAction(item, action, actionConfig) {
        const id = item.id;
        const push = getPush();

        const dismiss = (after) => {
            push.markAsRead?.(id);
            push.removeNotification?.(id);
            after?.();
        };

        if (action === 'read' || action === 'ignore') {
            dismiss();
        } else if (action === 'view-page') {
            const targetPath = actionConfig?.path || (item.category === 'software' && item.source === 'vi' ? '/vitool' : '/map');
            dismiss(() => {
                if (targetPath) window.location.href = targetPath;
            });
        } else if (action === 'view-system') {
            const url = actionConfig?.url || item.targetUrl || '';
            dismiss(() => {
                if (url) window.open(url, '_blank');
            });
        }
    }

    // 格式化数据供给 <cgo-notice-center>
    function getFormattedItems() {
        const rawItems = getPush().items || [];
        return rawItems.map((item) => {
            const seedName = {
                ann_seed_ops: 'ops',
                ann_seed_map: 'map',
                ann_seed_ads: 'promo',
            }[item.id];
            const localizedTitle = seedName
                ? trNotice(`seed.${seedName}.title`, item.title)
                : item.title;

            let imgUrl = item.imageUrl || item.image_url || item.image || item.img || null;
            let textContent = item.content || '';
            if (seedName) textContent = trNotice(`seed.${seedName}.content`, textContent);

            if (!imgUrl && typeof textContent === 'string') {
                const trimmed = textContent.trim();
                if (/^(https?:\/\/|\/|\.\.\/|).+\.(jpg|jpeg|png|gif|webp|svg)(\?.*)?$/i.test(trimmed)) {
                    imgUrl = trimmed;
                    textContent = '';
                }
            }

            return {
                id: item.id,
                rawItem: item,
                category: item.category || 'software',
                title: localizedTitle,
                content: textContent,
                imageUrl: imgUrl,
                actions: buildActionsForItem(item)
            };
        });
    }

    // 向单个容器挂载并同步 CGoUI <cgo-notice-center>
    function renderToContainer(container) {
        if (!container || !document.contains(container)) return;

        let centerEl = container.querySelector('cgo-notice-center');
        if (!centerEl) {
            container.innerHTML = '';
            centerEl = document.createElement('cgo-notice-center');
            container.appendChild(centerEl);

            // 监听清空通知事件
            centerEl.addEventListener('cgo-notice-clear', (e) => {
                e.stopPropagation();
                getPush().clearAllNonPromotion?.() || getPush().clearAll?.();
            });

            // 监听免打扰切换事件
            centerEl.addEventListener('cgo-notice-mute-toggle', (e) => {
                e.stopPropagation();
                getPush().toggleMute();
            });

            // 监听操作按钮事件
            centerEl.addEventListener('cgo-notice-action', (e) => {
                e.stopPropagation();
                const item = e.detail?.item?.rawItem || e.detail?.item;
                const actionDetail = e.detail?.eventDetail;
                if (!item || !actionDetail) return;
                handleAction(item, actionDetail.action, actionDetail.actionConfig);
            });

            // 监听卡片点击
            centerEl.addEventListener('click', (e) => {
                const card = e.target.closest('cgo-notice-card');
                if (!card) return;
                // 如果点到了操作按钮，让 action 处理，不重复触发 click
                if (e.target.closest('cgo-button') || e.target.closest('.card-action-btn') || e.target.closest('.card-close')) return;
                const itemId = card.getAttribute('notice-id') || card.dataset?.id;
                const foundItem = (getPush().items || []).find(x => String(x.id) === String(itemId));
                if (foundItem) {
                    getPush().trigger?.('click', foundItem);
                }
            });
        }

        // 同步属性
        centerEl.title = tr('title', '通知中心');
        centerEl.muted = !!getPush().isMuted;
        centerEl.items = getFormattedItems();
    }

    // 向所有已挂载且在 DOM 中的容器渲染
    function render() {
        for (const container of targetContainers) {
            if (!document.contains(container)) {
                targetContainers.delete(container);
            }
        }
        targetContainers.forEach(renderToContainer);
    }

    let renderTimer = null;
    function scheduleRender() {
        if (renderTimer) clearTimeout(renderTimer);
        renderTimer = setTimeout(() => {
            renderTimer = null;
            render();
        }, 16);
    }

    function handlePushChange() {
        scheduleRender();
    }

    function attachListeners() {
        const push = getPush();
        if (!push || listenedPush === push) return;
        detachListeners();
        push.on('change', handlePushChange);
        push.on('mute', handlePushChange);
        listenedPush = push;
    }

    function detachListeners() {
        if (!listenedPush) return;
        listenedPush.off('change', handlePushChange);
        listenedPush.off('mute', handlePushChange);
        listenedPush = null;
    }

    // Provider 重建桥接后重新绑定
    window.addEventListener('cgopush:bridge-ready', () => {
        if (targetContainers.size > 0) {
            attachListeners();
            render();
        }
    });
    global.CGoI18n?.subscribe(() => scheduleRender());

    global.CGoPushCenter = {
        mount(container) {
            if (typeof container === 'string') {
                container = document.querySelector(container);
            }
            if (!container) return;

            targetContainers.add(container);
            attachListeners();
            renderToContainer(container);
        },

        unmount(container) {
            if (container) {
                targetContainers.delete(container);
                if (document.contains(container)) {
                    container.innerHTML = '';
                }
                if (targetContainers.size === 0) detachListeners();
            } else {
                targetContainers.forEach((c) => {
                    if (document.contains(c)) c.innerHTML = '';
                });
                targetContainers.clear();
                detachListeners();
            }
        },

        refresh() {
            render();
        },
    };
})(window);
