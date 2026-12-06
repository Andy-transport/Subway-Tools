(function (global) {
    if (typeof window === 'undefined' || !global.CGoPush) return;

    const CGoPush = global.CGoPush;

    function getCurrentPath() {
        return window.location.pathname || '/';
    }

    // 判断某个通知是否应在当前页面显示气泡（作用范围由服务端严格隔离，命中本页即允许弹出）
    function shouldShowBubble(item) {
        if (CGoPush.isMuted) return false;
        if (item.category === 'promotion') return false;
        if (item.displayMode === 'hidden' || item.display_mode === 'hidden') return false;
        return true;
    }

    let popupHost = null;

    function getPopupHost() {
        if (!popupHost || !document.body.contains(popupHost)) {
            popupHost = document.querySelector('cgo-notice-popup');
            if (!popupHost) {
                popupHost = document.createElement('cgo-notice-popup');
                document.body.appendChild(popupHost);
            }

            // 监听关闭事件
            popupHost.addEventListener('cgo-popup-close', (e) => {
                // 关闭仅隐藏气泡，不标记已读（保留在通知中心中）
            });

            // 监听操作按钮事件
            popupHost.addEventListener('cgo-popup-action', (e) => {
                const id = e.detail?.id;
                const action = e.detail?.eventDetail?.action;
                const foundItem = (CGoPush.items || []).find((x) => String(x.id) === String(id));
                if (foundItem) {
                    CGoPush.markAsRead?.(id);
                    CGoPush.removeNotification?.(id);
                }
            });

            // 监听卡片主体点击
            popupHost.addEventListener('click', (e) => {
                const card = e.target.closest('cgo-notice-card');
                if (!card) return;
                if (e.target.closest('.card-close') || e.target.closest('.card-action-btn') || e.target.closest('cgo-button')) return;

                const id = card.getAttribute('notice-id') || card.dataset?.id;
                const item = (CGoPush.items || []).find((x) => String(x.id) === String(id));
                if (!item) return;

                if (item.category === 'system') {
                    const url = item.targetUrl || item.target_url;
                    if (url) window.open(url, '_blank');
                    CGoPush.removeNotification?.(item.id);
                    popupHost.remove?.(id);
                } else {
                    dismissAllCards();
                    CGoPush.trigger?.('open-center', item);
                }
            });
        }
        return popupHost;
    }

    function showPopup(item) {
        const host = getPopupHost();
        if (!host || typeof host.push !== 'function') return;

        const catConfig = CGoPush.CATEGORIES[item.category] || CGoPush.CATEGORIES.software;
        const duration = (item.displayMode === 'popup' || item.display_mode === 'popup') ? 0 : 6000;

        let imgUrl = item.imageUrl || item.image_url || item.image || item.img || null;
        let textContent = item.content || '';
        if (!imgUrl && typeof textContent === 'string') {
            const trimmed = textContent.trim();
            if (/^(https?:\/\/|\/|\.\.\/|).+\.(jpg|jpeg|png|gif|webp|svg)(\?.*)?$/i.test(trimmed)) {
                imgUrl = trimmed;
                textContent = '';
            }
        }

        host.push({
            id: item.id,
            category: item.category || 'software',
            title: item.title,
            content: textContent,
            imageUrl: imgUrl,
        }, duration);
    }

    function dismissAllCards() {
        if (popupHost && typeof popupHost.clear === 'function') {
            popupHost.clear();
        } else if (popupHost && Array.isArray(popupHost._popups)) {
            popupHost._popups.forEach((p) => popupHost.remove(p.id));
        }
    }

    let poppedIds = new Set();
    try {
        const saved = localStorage.getItem('cgopush_popped_ids');
        const list = JSON.parse(saved || '[]');
        poppedIds = new Set(list.map(String));
    } catch (e) {}

    function markAsPopped(id) {
        const strId = String(id);
        poppedIds.add(strId);
        try {
            localStorage.setItem('cgopush_popped_ids', JSON.stringify(Array.from(poppedIds)));
        } catch (e) {}
    }

    const shownSessionIds = new Set();

    // 监听数据变化以触发气泡显示
    CGoPush.on('change', () => {
        CGoPush.items.forEach((item) => {
            if (CGoPush.isRead(item.id)) return;
            if (poppedIds.has(String(item.id))) return;
            if (shownSessionIds.has(item.id)) return;
            if (!shouldShowBubble(item)) return;

            shownSessionIds.add(item.id);
            markAsPopped(item.id);

            setTimeout(() => {
                const stillExists = CGoPush.items.some((x) => x.id === item.id);
                if (stillExists && !CGoPush.isRead(item.id)) {
                    showPopup(item);
                }
            }, shownSessionIds.size * 300);
        });
    });

    CGoPush.on('push', (item) => {
        if (CGoPush.isRead(item.id)) return;
        if (poppedIds.has(String(item.id))) return;
        if (!shouldShowBubble(item)) return;
        shownSessionIds.add(item.id);
        markAsPopped(item.id);
        showPopup(item);
    });

    // 监听全局 cgopush:dismiss-popups 事件
    if (typeof window !== 'undefined') {
        window.addEventListener('cgopush:dismiss-popups', () => {
            dismissAllCards();
        });
    }

    global.CGoPushPopup = {
        show: showPopup,
        dismissAll: dismissAllCards,
    };
})(window);
