(function (global) {
    if (typeof window === 'undefined' || !global.CGoPush) return;

    const CGoPush = global.CGoPush;

    let boundBadges = [];

    function updateBadges() {
        const count = CGoPush.getUnreadCount();

        boundBadges.forEach(({ element, className }) => {
            if (!element) return;
            if (element.tagName === 'CGO-BUTTON' && className === 'options-btn-badge') {
                element.dot = count > 0;
                const stale = element.querySelector('.' + className);
                if (stale) stale.remove();
                return;
            }
            let badge = element.querySelector('.' + className);

            if (count > 0) {
                if (!badge) {
                    badge = document.createElement('span');
                    badge.className = className;
                    badge.setAttribute('aria-hidden', 'true');
                    element.appendChild(badge);
                } else if (className === 'options-btn-badge' && badge.textContent) {
                    badge.textContent = '';
                }
            } else if (badge) {
                badge.remove();
            }
        });
    }

    CGoPush.on('change', updateBadges);

    global.CGoPushBadge = {
        // 绑定一个 DOM 节点，在有未读消息时向其添加简约红点元素或同步 <cgo-button dot>
        bind(element, className = 'options-btn-badge') {
            const el = typeof element === 'string' ? document.querySelector(element) : element;
            if (!el) return;

            if (!boundBadges.some((x) => x.element === el && x.className === className)) {
                boundBadges.push({ element: el, className });
            }
            updateBadges();
        },
        unbind(element) {
            let el = typeof element === 'string' ? document.querySelector(element) : element;
            boundBadges = boundBadges.filter((x) => x.element !== el);
        },
    };
})(window);
