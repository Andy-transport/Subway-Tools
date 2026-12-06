(function (global) {
    if (typeof window === 'undefined') return;

    const LISTENERS = {};

    global.CGoPush = {
        config: {
            app: 'map',
            scope: '',
            apiBase: '/api/announcements',
            pollInterval: 30000,
            fallbackPollInterval: 120000,
            cityCode: '',
        },

        CATEGORIES: {
            software: { title: '软件消息', color: '#00a0e9', icon: 'map' },
            operation: { title: '运营信息', color: '#eb9605', icon: 'info' },
            promotion: { title: '推广内容', color: '#009f3c', icon: 'bookmark' },
            system: { title: '系统消息', color: '#78848b', icon: 'chat-bubble' },
        },

        // 加载的公告/通知列表
        items: [],

        // 轮询定时器
        _pollTimer: null,

        // SSE 实时连接
        _sseSource: null,
        _sseReconnectTimer: null,
        _sseConnected: false,
        _lifecycleBound: false,

        // 免打扰模式
        isMuted: false,

        _isOffline() {
            return typeof navigator !== 'undefined' && navigator.onLine === false;
        },

        _isHidden() {
            return typeof document !== 'undefined' && document.hidden === true;
        },

        _pause() {
            this.stopSSE();
            this.stopPoll();
        },

        _resume() {
            if (this._isHidden() || this._isOffline()) return;
            this.fetchAnnouncements();
            if (typeof EventSource === 'undefined') {
                this.startPoll(this.config.pollInterval);
            } else {
                this.startSSE();
                // SSE 握手完成前先留一条兜底轮询，connected 到达时会立即停掉它
                this.startPoll(this.config.fallbackPollInterval);
            }
        },

        _bindLifecycle() {
            if (this._lifecycleBound) return;
            this._lifecycleBound = true;
            if (typeof document !== 'undefined') {
                document.addEventListener('visibilitychange', () => {
                    if (this._isHidden()) {
                        this._pause();
                    } else {
                        this._resume();
                    }
                });
            }
            if (typeof window !== 'undefined') {
                window.addEventListener('online', () => {
                    this._resume();
                });
                window.addEventListener('offline', () => {
                    this._pause();
                });
            }
        },

        // 初始化
        init(config = {}) {
            Object.assign(this.config, config);
            this.healPoisonedCache();
            this.loadReadIds();
            this.loadDismissedIds();
            this.loadMuteState();
            this._pause();
            this._bindLifecycle();
            this._resume();
            this.trigger('init');
        },

        // 自动自愈历史版本中因未登录状态被误写入 cgopush_dismissed_ids 的本地缓存
        healPoisonedCache() {
            try {
                const healKey = 'cgo_auth_notices_healed_v2';
                if (!localStorage.getItem(healKey)) {
                    localStorage.removeItem('cgopush_dismissed_ids');
                    localStorage.removeItem('cgopush_popped_ids');
                    localStorage.removeItem('cgopush_item_fingerprints');
                    localStorage.setItem(healKey, 'true');
                }
            } catch (e) {}
        },

        // 已读状态本地持久化管理
        readIds: new Set(),
        loadReadIds() {
            try {
                // 兼容旧版的 help_notice_seen_ids 与新版 cgopush_read_ids
                const oldSeen = localStorage.getItem('help_notice_seen_ids');
                const newSeen = localStorage.getItem('cgopush_read_ids');
                const list = JSON.parse(newSeen || oldSeen || '[]');
                this.readIds = new Set(list.map(String));
            } catch (e) {
                this.readIds = new Set();
            }
        },
        saveReadIds() {
            try {
                localStorage.setItem('cgopush_read_ids', JSON.stringify(Array.from(this.readIds)));
            } catch (e) {}
        },
        markAsRead(id) {
            this.readIds.add(String(id));
            this.saveReadIds();
            this.trigger('change');
        },
        markAllAsRead() {
            this.items.forEach((item) => this.readIds.add(String(item.id)));
            this.saveReadIds();
            this.trigger('change');
        },
        isRead(id) {
            return this.readIds.has(String(id));
        },

        isDismissed(id) {
            return this.dismissedIds.has(String(id));
        },

        // 免打扰状态持久化管理
        loadMuteState() {
            try {
                this.isMuted = localStorage.getItem('cgopush_muted') === 'true';
            } catch (e) {
                this.isMuted = false;
            }
        },
        toggleMute() {
            this.isMuted = !this.isMuted;
            try {
                localStorage.setItem('cgopush_muted', String(this.isMuted));
            } catch (e) {}
            this.trigger('mute', this.isMuted);
            this.trigger('change');
        },

        // 已忽略/已清除通知本地持久化管理
        dismissedIds: new Set(),
        loadDismissedIds() {
            try {
                const saved = localStorage.getItem('cgopush_dismissed_ids');
                const list = JSON.parse(saved || '[]');
                const cleanList = list.filter((id) => id !== 'ann_seed_ads');
                this.dismissedIds = new Set(cleanList.map(String));
                localStorage.setItem('cgopush_dismissed_ids', JSON.stringify(cleanList));
            } catch (e) {
                this.dismissedIds = new Set();
            }
        },
        saveDismissedIds() {
            try {
                // 确保绝不持久化任何 promotion 推广类的 id
                const nonPromoDismissed = Array.from(this.dismissedIds).filter((id) => {
                    const found = this.items.find((x) => String(x.id) === String(id));
                    return !(found && found.category === 'promotion') && id !== 'ann_seed_ads';
                });
                localStorage.setItem('cgopush_dismissed_ids', JSON.stringify(nonPromoDismissed));
            } catch (e) {}
        },

        // 物理移除一条通知（忽略/已读清除操作，推广内容 category === 'promotion' 保持长驻）
        removeNotification(id) {
            const strId = String(id);
            const target = this.items.find((x) => x.id === strId);
            if (target && (target.category === 'promotion' || target.id === 'ann_seed_ads')) {
                return;
            }
            this.dismissedIds.add(strId);
            this.saveDismissedIds();
            // 移出列表的同时置为已读：否则红点会按「未读但已不在列表」继续计数。
            this.readIds.add(strId);
            this.saveReadIds();
            const before = this.items.length;
            this.items = this.items.filter((x) => x.id !== strId);
            if (this.items.length !== before) {
                this.trigger('change');
            }
        },

        // 清除所有非推广类通知并持久化（严禁清除任何 promotion 推广卡片）
        clearAllNonPromotion() {
            this.items.forEach((x) => {
                if (x.category !== 'promotion' && x.id !== 'ann_seed_ads') {
                    this.dismissedIds.add(String(x.id));
                    this.readIds.add(String(x.id));
                } else {
                    this.dismissedIds.delete(String(x.id));
                }
            });
            this.saveDismissedIds();
            this.saveReadIds();
            this.items = this.items.filter((x) => x.category === 'promotion' || x.id === 'ann_seed_ads');
            this.trigger('change');
        },

        // 获取当前未读项的总数（只计非推广类型）
        getUnreadCount() {
            return this.items.filter((item) => item.category !== 'promotion' && !this.isRead(item.id)).length;
        },

        // 主动推入一条通知（如即时反馈、轮询新消息）
        push(item) {
            if (!item || !item.id) return;
            const normalized = this.normalizeItem(item);
            const strId = normalized.id;

            // 旧版 vitool_unread_notices 会在每次重绘通知中心时再次灌入同一条
            // 即时消息。已读/已清除状态是幂等事实，不能因为桥接重绘而重新入列。
            // 推广内容按“长期展示”规则保留，不受此门控影响。
            if (
                normalized.category !== 'promotion' &&
                (this.readIds.has(strId) || this.dismissedIds.has(strId))
            ) {
                return;
            }

            // 过滤重复
            if (this.items.some((x) => x.id === strId)) return;
            this.items.unshift(normalized);

            this.trigger('push', normalized);
            this.trigger('change');
        },

        // 统一数据格式
        normalizeItem(item) {
            let category = item.category || 'software';
            if (
                item.id === 'ann_seed_ads' ||
                item.title === '推广信息' ||
                item.title === '推广内容' ||
                (item.id && String(item.id).includes('ads'))
            ) {
                category = 'promotion';
            }
            const catConfig = this.CATEGORIES[category] || this.CATEGORIES.software;
            return {
                id: String(item.id),
                title: item.title || catConfig.title,
                content: item.content || item.detail || '',
                category: category,
                source: item.source || 'all', // 软件消息子来源: 'map' | 'vi' | 'all'
                scopes: item.scopes || { mode: 'all', targets: [] },
                level: item.level || 'info',
                color: item.color || catConfig.color,
                icon: item.icon || catConfig.icon,
                image: item.image || '',
                displayMode: item.displayMode || item.display_mode || 'normal',
                alwaysShow: !!(
                    item.alwaysShow ||
                    item.always_show ||
                    item.displayMode === 'popup' ||
                    item.display_mode === 'popup'
                ),
                targetUrl: item.targetUrl || item.target_url || '', // 系统消息跳转地址
                createdAt: item.createdAt || item.created_at || new Date().toISOString(),
                updatedAt:
                    item.updatedAt || item.updated_at || item.createdAt || item.created_at || new Date().toISOString(),
            };
        },

        // 从后台拉取公告
        async fetchAnnouncements() {
            if (this._isOffline()) return [];
            try {
                const url = `${this.config.apiBase}?app=${encodeURIComponent(this.config.app)}&city=${encodeURIComponent(this.config.cityCode || '')}&scope=${encodeURIComponent(this.config.scope || '')}`;
                const res = await fetch(url);
                if (!res.ok) throw new Error(`HTTP ${res.status}`);
                const data = await res.json();
                const allFetched = (data.announcements || []).map((x) => this.normalizeItem(x));

                // 只有「用户可见内容」变了才重新提醒。
                //
                // 原判据是服务端 updated_at，但 updateAnnouncement 对任何一次保存
                // （改排序、切上下线、调投放范围）都会 `updated_at = now()`，于是
                // 每个客户端都会把已读 / 已清除 / 已弹窗三个标记删掉重来——这就是
                // 「已读仍重复提醒、通知中心清不掉」。改为对标题/正文/图片/级别/
                // 跳转地址取指纹，后台的非内容调整不再打扰用户。
                let fingerprints = {};
                try {
                    fingerprints = JSON.parse(localStorage.getItem('cgopush_item_fingerprints') || '{}');
                } catch (e) {}

                let poppedList = [];
                try {
                    poppedList = JSON.parse(localStorage.getItem('cgopush_popped_ids') || '[]');
                } catch (e) {}
                let poppedSet = new Set(poppedList.map(String));

                let changedAny = false;

                allFetched.forEach((item) => {
                    const idStr = String(item.id);
                    const fp = [item.title, item.content, item.image, item.level, item.targetUrl]
                        .map((x) => String(x || ''))
                        .join('');
                    const oldFp = fingerprints[idStr];

                    if (oldFp !== undefined && oldFp !== fp) {
                        this.dismissedIds.delete(idStr);
                        this.readIds.delete(idStr);
                        poppedSet.delete(idStr);
                        changedAny = true;
                    }
                    fingerprints[idStr] = fp;
                });

                if (changedAny) {
                    this.saveDismissedIds();
                    this.saveReadIds();
                    try {
                        localStorage.setItem('cgopush_popped_ids', JSON.stringify(Array.from(poppedSet)));
                    } catch (e) {}
                }
                try {
                    localStorage.setItem('cgopush_item_fingerprints', JSON.stringify(fingerprints));
                    localStorage.removeItem('cgopush_item_timestamps'); // 淘汰旧判据残留
                } catch (e) {}

                const fetched = allFetched.filter(
                    (x) => x.category === 'promotion' || !this.dismissedIds.has(String(x.id))
                );

                // 保留非公告类型的即时会话通知（如反馈、回复等消息）
                const localFeedbacks = this.items.filter(
                    (x) =>
                        (x.id.startsWith('feedback_') || x.id.startsWith('reply_') || x.sender) &&
                        !this.dismissedIds.has(String(x.id))
                );

                // 合并去重
                const merged = [...fetched];
                localFeedbacks.forEach((lf) => {
                    if (!merged.some((x) => x.id === lf.id)) {
                        merged.push(lf);
                    }
                });

                this.items = merged;

                this.trigger('fetch', fetched);
                this.trigger('change');
                return fetched;
            } catch (e) {
                if (e instanceof TypeError) {
                    console.debug('[CGoPush] Network unavailable, will retry:', e.message);
                } else {
                    console.error('[CGoPush] Fetch announcements failed:', e);
                }
                return [];
            }
        },

        // 开启轮询
        startPoll(interval) {
            if (this._pollTimer || this._isHidden()) return;
            this._pollTimer = setInterval(() => {
                this.fetchAnnouncements();
            }, interval || this.config.pollInterval);
        },

        // 关闭轮询
        stopPoll() {
            if (this._pollTimer) {
                clearInterval(this._pollTimer);
                this._pollTimer = null;
            }
        },

        // 建立 SSE 实时连接（与轮询互斥：连接成功时停掉兜底轮询）
        startSSE() {
            if (this._sseSource) return; // 已有连接
            if (typeof EventSource === 'undefined') return; // 环境不支持
            if (this._isOffline() || this._isHidden()) return; // 离线或后台时不建连

            const sseUrl = `${this.config.apiBase}/sse`;
            try {
                const es = new EventSource(sseUrl);
                this._sseSource = es;

                es.addEventListener('connected', () => {
                    this._sseConnected = true;
                    // 实时通道已建立，停掉兜底轮询并确认一次最新数据
                    this.stopPoll();
                    this.fetchAnnouncements();
                });

                es.addEventListener('announcement-changed', () => {
                    // 略微延迟 150ms，等数据库事务完全提交
                    setTimeout(() => this.fetchAnnouncements(), 150);
                });

                es.addEventListener('reconnect', () => {
                    // 服务端要求重连（达到最大连接时间）
                    this.stopSSE();
                    this._sseReconnectTimer = setTimeout(() => this.startSSE(), 1000);
                });

                es.onerror = () => {
                    this._sseConnected = false;
                    this.stopSSE();
                    if (this._isHidden() || this._isOffline()) return;
                    // 断连后回退到慢速兜底轮询，并在 30~60 秒后随机延迟重连
                    this.startPoll(this.config.fallbackPollInterval);
                    const delay = 30000 + Math.random() * 30000;
                    this._sseReconnectTimer = setTimeout(() => this.startSSE(), delay);
                };
            } catch (e) {
                // EventSource 可能因跨域等原因失败，静默回退至兜底轮询
                this.startPoll(this.config.fallbackPollInterval);
            }
        },

        stopSSE() {
            if (this._sseReconnectTimer) {
                clearTimeout(this._sseReconnectTimer);
                this._sseReconnectTimer = null;
            }
            if (this._sseSource) {
                try {
                    this._sseSource.close();
                } catch (e) {}
                this._sseSource = null;
            }
            this._sseConnected = false;
        },

        // 事件订阅
        on(event, callback) {
            (LISTENERS[event] ??= []).push(callback);
        },
        off(event, callback) {
            if (!LISTENERS[event]) return;
            LISTENERS[event] = LISTENERS[event].filter((x) => x !== callback);
        },
        trigger(event, data) {
            if (!LISTENERS[event]) return;
            LISTENERS[event].forEach((cb) => {
                try {
                    cb(data);
                } catch (e) {
                    console.error(e);
                }
            });
        },
    };
})(window);
