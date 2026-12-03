(() => {
  // vendor/cgo-wm.c1a2b556/builtin-addons.js
  var DEFAULT_PALETTE_COLORS = Object.freeze([
    { name: "\u5E95\u8272\u84DD(\u8F83\u6D45)", value: "#092f52" },
    { name: "\u6587\u5B57\u84DD(\u8F83\u6DF1)", value: "#002538" },
    { name: "\u767D\u8272", value: "#ffffff" },
    { name: "1\u53F7\u7EBF\u516B\u901A\u7EBF", value: "#c23a30" },
    { name: "2\u53F7\u7EBF", value: "#006098" },
    { name: "3\u53F7\u7EBF", value: "#e60033" },
    { name: "4\u53F7\u7EBF\u5927\u5174\u7EBF", value: "#008e9c" },
    { name: "5\u53F7\u7EBF", value: "#a6217f" },
    { name: "6\u53F7\u7EBF", value: "#d29700" },
    { name: "7\u53F7\u7EBF", value: "#fac671" },
    { name: "8\u53F7\u7EBF", value: "#009b6b" },
    { name: "9\u53F7\u7EBF", value: "#8fc31f" },
    { name: "10\u53F7\u7EBF", value: "#009bc0" },
    { name: "11\u53F7\u7EBF", value: "#ed796b" },
    { name: "12\u53F7\u7EBF", value: "#c76b00" },
    { name: "13\u53F7\u7EBF", value: "#f9e700" },
    { name: "14\u53F7\u7EBF", value: "#d5a7a1" },
    { name: "15\u53F7\u7EBF", value: "#6a357d" },
    { name: "16\u53F7\u7EBF", value: "#76a32d" },
    { name: "17\u53F7\u7EBF", value: "#00a9a9" },
    { name: "18\u53F7\u7EBF", value: "#5654a2" },
    { name: "19\u53F7\u7EBF", value: "#d6abc1" },
    { name: "22\u53F7\u7EBF", value: "#f7c8ce" },
    { name: "\u4EA6\u5E84\u7EBF", value: "#e40077" },
    { name: "\u623F\u5C71\u7EBF\u71D5\u623F\u7EBF", value: "#e46022" },
    { name: "S1\u7EBF", value: "#b25921" },
    { name: "\u660C\u5E73\u7EBF", value: "#de82b2" },
    { name: "28\u53F7\u7EBF", value: "#35570b" },
    { name: "\u6709\u8F68\u7535\u8F66", value: "#e6081b" },
    { name: "\u9996\u90FD\u673A\u573A\u7EBF", value: "#a29bbb" },
    { name: "\u5927\u5174\u673A\u573A\u7EBF", value: "#004ba0" }
  ]);
  var BASE_PALETTE_NAME = "\u5317\u4EAC\u5730\u94C1";
  var BUILTIN_CITY_PALETTES = Object.freeze([
    { name: "\u5929\u6D25\u8F68\u9053\u4EA4\u901A", file: "plugin/PaletteDemo.json" },
    { name: "\u4E0A\u6D77\u8F68\u9053\u4EA4\u901A", file: "plugin/Palette-Shanghai.json" },
    { name: "\u5E7F\u5DDE\u5730\u94C1", file: "plugin/Palette-Guangzhou.json" },
    { name: "\u6DF1\u5733\u5730\u94C1", file: "plugin/Palette-Shenzhen.json" },
    { name: "\u6210\u90FD\u5730\u94C1", file: "plugin/Palette-Chengdu.json" },
    { name: "\u91CD\u5E86\u8F68\u9053\u4EA4\u901A", file: "plugin/Palette-Chongqing.json" },
    { name: "\u676D\u5DDE\u5730\u94C1", file: "plugin/Palette-Hangzhou.json" },
    { name: "\u5357\u4EAC\u5730\u94C1", file: "plugin/Palette-Nanjing.json" },
    { name: "\u6B66\u6C49\u5730\u94C1", file: "plugin/Palette-Wuhan.json" },
    { name: "\u897F\u5B89\u5730\u94C1", file: "plugin/Palette-Xian.json" },
    { name: "\u90D1\u5DDE\u5730\u94C1", file: "plugin/Palette-Zhengzhou.json" },
    { name: "\u6E2F\u94C1 MTR", file: "plugin/Palette-MTR.json" }
  ]);
  var BUILTIN_CITY_PALETTE_NAMES = new Set(BUILTIN_CITY_PALETTES.map((p) => p.name));
  function ensureTrailingSlash(path) {
    if (!path) return "/";
    return path.endsWith("/") ? path : `${path}/`;
  }
  function resolveSiteRoot(manager) {
    const win = manager?.windowRef;
    const raw = manager?.host?.siteRoot || win?.SITE_ROOT || "/";
    return ensureTrailingSlash(raw);
  }
  function resolveVitoolRoot(manager) {
    const siteRoot = resolveSiteRoot(manager);
    const raw = manager?.host?.vitoolRoot || `${siteRoot}vitool/`;
    return ensureTrailingSlash(raw);
  }
  function resolveHostAssetUrl(baseRoot, relativePath, windowRef) {
    const baseHref = windowRef?.location?.href || "https://centralgo.site/";
    try {
      const resolvedBase = new URL(ensureTrailingSlash(baseRoot), baseHref);
      return new URL(relativePath, resolvedBase).href;
    } catch {
      return `${ensureTrailingSlash(baseRoot)}${relativePath}`;
    }
  }
  async function writeClipboardText(windowRef, text) {
    const nav = windowRef?.navigator;
    if (nav?.clipboard?.writeText) {
      await nav.clipboard.writeText(text);
      return true;
    }
    return false;
  }
  function createBuiltinIconNode(doc, manager, name, size = 14) {
    if (manager?.host?.iconElementFactory) {
      const custom = manager.host.iconElementFactory(name, doc);
      if (custom) return custom;
    }
    const el = doc.createElement("cgo-icon");
    el.setAttribute("name", name);
    el.setAttribute("size", String(size));
    return el;
  }
  function createPaletteMount(manager, addonManager) {
    const canUsePalette = () => {
      const perm = manager.windowRef?.PermissionClient;
      return !perm || perm.canUse("plugin.palette.use");
    };
    const canCustomPalette = () => {
      const perm = manager.windowRef?.PermissionClient;
      return !perm || perm.canUse("plugin.palette.custom_edit");
    };
    function cloneDefaultColors() {
      return DEFAULT_PALETTE_COLORS.map((c) => ({ ...c }));
    }
    function loadPaletteStore() {
      const hasAdvanced = canCustomPalette();
      const shared = addonManager.getSharedData("palette", null);
      let library = { [BASE_PALETTE_NAME]: cloneDefaultColors() };
      let activeName = BASE_PALETTE_NAME;
      let hadSaved = false;
      if (shared && typeof shared === "object" && shared.library && typeof shared.library === "object") {
        hadSaved = true;
        library = {};
        for (const [name, list] of Object.entries(shared.library)) {
          if (!hasAdvanced && name !== BASE_PALETTE_NAME && !BUILTIN_CITY_PALETTE_NAMES.has(name)) continue;
          if (Array.isArray(list)) {
            library[name] = list.filter((c) => c && c.name && c.value).map((c) => ({ name: String(c.name), value: String(c.value) }));
          }
        }
        if (!library[BASE_PALETTE_NAME]) library[BASE_PALETTE_NAME] = cloneDefaultColors();
        activeName = shared.activeName && library[shared.activeName] ? shared.activeName : BASE_PALETTE_NAME;
      } else if (hasAdvanced && manager.storage) {
        try {
          const savedLibRaw = manager.storage.getItem("palette_plugin_library");
          const savedName = manager.storage.getItem("palette_plugin_active_name");
          const savedColorsRaw = manager.storage.getItem("palette_plugin_colors");
          if (savedLibRaw || savedName || savedColorsRaw) {
            hadSaved = true;
            if (savedLibRaw) {
              const parsed = JSON.parse(savedLibRaw);
              if (parsed && typeof parsed === "object") library = parsed;
            }
            if (!library[BASE_PALETTE_NAME]) library[BASE_PALETTE_NAME] = cloneDefaultColors();
            if (savedName && library[savedName]) {
              activeName = savedName;
            } else if (savedColorsRaw) {
              const parsedColors = JSON.parse(savedColorsRaw);
              if (Array.isArray(parsedColors)) library[BASE_PALETTE_NAME] = parsedColors;
            }
            addonManager.setSharedData("palette", { schema: 1, activeName, library });
          }
        } catch {
        }
      }
      const currentColors = [...library[activeName] || library[BASE_PALETTE_NAME] || cloneDefaultColors()];
      return { library, activeName, currentColors, hadSaved };
    }
    function savePaletteStore(activeName, library) {
      addonManager.setSharedData("palette", {
        schema: 1,
        activeName,
        library
      });
      if (manager.storage) {
        try {
          manager.storage.setItem("palette_plugin_active_name", activeName);
          manager.storage.setItem("palette_plugin_library", JSON.stringify(library));
          manager.storage.setItem("palette_plugin_colors", JSON.stringify(library[activeName] || []));
        } catch {
        }
      }
    }
    return function mountPalette(container) {
      const doc = manager.documentRef;
      const win = manager.windowRef;
      let isEditMode = false;
      let feedbackTimer = null;
      let store = loadPaletteStore();
      container.replaceChildren();
      const root = doc.createElement("div");
      root.className = "cgowm-palette-root";
      const headerBar = doc.createElement("div");
      headerBar.className = "cgowm-palette-header";
      const activeBadge = doc.createElement("span");
      activeBadge.className = "cgowm-palette-active-name";
      const feedbackEl = doc.createElement("span");
      feedbackEl.className = "cgowm-palette-feedback";
      feedbackEl.hidden = true;
      headerBar.append(activeBadge, feedbackEl);
      const scrollBox = doc.createElement("div");
      scrollBox.className = "cgowm-palette-scroll";
      const grid = doc.createElement("div");
      grid.className = "cgowm-palette-grid";
      scrollBox.appendChild(grid);
      const footer = doc.createElement("div");
      footer.className = "cgowm-palette-footer";
      const addBtn = doc.createElement("button");
      addBtn.type = "button";
      addBtn.className = "cgowm-palette-btn is-primary";
      addBtn.textContent = "\u6DFB\u52A0";
      const editBtn = doc.createElement("button");
      editBtn.type = "button";
      editBtn.className = "cgowm-palette-btn";
      editBtn.textContent = "\u7F16\u8F91";
      const manageWrap = doc.createElement("div");
      manageWrap.className = "cgowm-palette-manage-wrap";
      const manageBtn = doc.createElement("button");
      manageBtn.type = "button";
      manageBtn.className = "cgowm-palette-btn cgowm-palette-manage-btn";
      manageBtn.textContent = "\u7BA1\u7406";
      const dropdown = doc.createElement("div");
      dropdown.className = "cgowm-palette-dropdown";
      dropdown.hidden = true;
      manageWrap.append(manageBtn, dropdown);
      footer.append(addBtn, editBtn, manageWrap);
      root.append(headerBar, scrollBox, footer);
      container.appendChild(root);
      function showFeedback(text) {
        feedbackEl.textContent = text;
        feedbackEl.hidden = false;
        if (feedbackTimer) win.clearTimeout(feedbackTimer);
        feedbackTimer = win.setTimeout(() => {
          feedbackEl.hidden = true;
        }, 2200);
      }
      function isOriginalColor(color) {
        return DEFAULT_PALETTE_COLORS.some((d) => d.name === color.name && d.value === color.value);
      }
      function render() {
        store = loadPaletteStore();
        const canUse = canUsePalette();
        const canCustom = canCustomPalette();
        footer.hidden = !canUse;
        footer.style.gridTemplateColumns = canCustom ? "" : "1fr";
        addBtn.hidden = !canCustom;
        editBtn.hidden = !canCustom;
        addBtn.disabled = !canCustom;
        editBtn.disabled = !canCustom;
        manageBtn.disabled = !canUse;
        manageBtn.textContent = canCustom ? "\u7BA1\u7406" : "\u5207\u6362\u8272\u677F";
        activeBadge.textContent = store.activeName;
        editBtn.textContent = isEditMode ? "\u5B8C\u6210" : "\u7F16\u8F91";
        editBtn.classList.toggle("is-active", isEditMode);
        grid.replaceChildren();
        store.currentColors.forEach((color, index) => {
          const item = doc.createElement("div");
          item.className = "cgowm-palette-item";
          const original = isOriginalColor(color);
          if (original) item.classList.add("is-original");
          if (isEditMode) item.classList.add("is-editing");
          item.title = `${color.name}: ${color.value}`;
          const swatch = doc.createElement("span");
          swatch.className = "cgowm-palette-swatch";
          swatch.dataset.color = color.value;
          swatch.style.backgroundColor = color.value;
          const info = doc.createElement("div");
          info.className = "cgowm-palette-info";
          const nameEl = doc.createElement("span");
          nameEl.className = "cgowm-palette-name";
          nameEl.textContent = color.name;
          const hexEl = doc.createElement("span");
          hexEl.className = "cgowm-palette-hex";
          hexEl.textContent = color.value;
          info.append(nameEl, hexEl);
          item.append(swatch, info);
          if (isEditMode && !original) {
            const delBtn = doc.createElement("button");
            delBtn.type = "button";
            delBtn.className = "cgowm-palette-del";
            delBtn.title = "\u5220\u9664\u6B64\u989C\u8272";
            delBtn.setAttribute("aria-label", "\u5220\u9664\u6B64\u989C\u8272");
            delBtn.appendChild(createBuiltinIconNode(doc, manager, "close", 10));
            delBtn.addEventListener("click", async (event) => {
              event.stopPropagation();
              const ok = await manager.dialogApi.confirm(`\u786E\u5B9A\u8981\u5220\u9664\u989C\u8272\u201C${color.name}\u201D\u5417\uFF1F`, { danger: true });
              if (!ok) return;
              store.currentColors.splice(index, 1);
              store.library[store.activeName] = [...store.currentColors];
              savePaletteStore(store.activeName, store.library);
              if (!store.currentColors.some((c) => !isOriginalColor(c))) {
                isEditMode = false;
              }
              render();
            });
            item.appendChild(delBtn);
          }
          item.addEventListener("click", async () => {
            if (isEditMode || !canUsePalette()) return;
            const result = await addonManager.invokeCapability("color.apply", {
              hex: color.value,
              name: color.name,
              source: "palette"
            });
            if (result?.handled) {
              showFeedback(`\u5DF2\u5E94\u7528 ${color.name}`);
              return;
            }
            try {
              const copied = await writeClipboardText(win, color.value);
              showFeedback(copied ? `\u5DF2\u590D\u5236 ${color.value}` : `${color.name} ${color.value}`);
            } catch {
              showFeedback(`${color.name} ${color.value}`);
            }
          });
          grid.appendChild(item);
        });
      }
      function renderManageMenu() {
        dropdown.replaceChildren();
        const canCustom = canCustomPalette();
        const names = Object.keys(store.library).sort((a, b) => {
          if (a === BASE_PALETTE_NAME) return -1;
          if (b === BASE_PALETTE_NAME) return 1;
          return a.localeCompare(b, "zh-CN");
        });
        names.forEach((name) => {
          const row = doc.createElement("div");
          row.className = `cgowm-palette-menu-item${name === store.activeName ? " is-active" : ""}`;
          const mark = doc.createElement("span");
          mark.className = "cgowm-palette-menu-mark";
          if (name === store.activeName) {
            mark.appendChild(createBuiltinIconNode(doc, manager, "check", 12));
          }
          const text = doc.createElement("span");
          text.className = "cgowm-palette-menu-text";
          text.textContent = name;
          row.append(mark, text);
          if (canCustom && name === store.activeName && name !== BASE_PALETTE_NAME) {
            const delPaletteBtn = doc.createElement("button");
            delPaletteBtn.type = "button";
            delPaletteBtn.className = "cgowm-palette-menu-del";
            delPaletteBtn.title = "\u5220\u9664\u8272\u677F";
            delPaletteBtn.setAttribute("aria-label", "\u5220\u9664\u8272\u677F");
            delPaletteBtn.appendChild(createBuiltinIconNode(doc, manager, "delete", 12));
            delPaletteBtn.addEventListener("click", async (event) => {
              event.stopPropagation();
              dropdown.hidden = true;
              const ok = await manager.dialogApi.confirm(`\u786E\u5B9A\u8981\u5F7B\u5E95\u5220\u9664\u8272\u677F\u201C${name}\u201D\u5417\uFF1F\u6B64\u64CD\u4F5C\u4E0D\u53EF\u6062\u590D\u3002`, { danger: true });
              if (!ok) return;
              delete store.library[name];
              savePaletteStore(BASE_PALETTE_NAME, store.library);
              render();
            });
            row.appendChild(delPaletteBtn);
          }
          row.addEventListener("click", (event) => {
            event.stopPropagation();
            dropdown.hidden = true;
            if (name !== store.activeName) {
              savePaletteStore(name, store.library);
              render();
            }
          });
          dropdown.appendChild(row);
        });
        const unloadedPresets = BUILTIN_CITY_PALETTES.filter((p) => !store.library[p.name]);
        if (unloadedPresets.length > 0) {
          const presetDivider = doc.createElement("div");
          presetDivider.className = "cgowm-palette-menu-divider";
          dropdown.appendChild(presetDivider);
          unloadedPresets.forEach((preset) => {
            const btn = doc.createElement("button");
            btn.type = "button";
            btn.className = "cgowm-palette-menu-item cgowm-palette-menu-preset";
            btn.dataset.palettePreset = preset.name;
            const mark = doc.createElement("span");
            mark.className = "cgowm-palette-menu-mark";
            const text = doc.createElement("span");
            text.className = "cgowm-palette-menu-text";
            text.textContent = preset.name;
            btn.append(mark, text);
            btn.addEventListener("click", async (event) => {
              event.stopPropagation();
              dropdown.hidden = true;
              if (typeof win.fetch !== "function") {
                showFeedback("\u5F53\u524D\u73AF\u5883\u672A\u627E\u5230\u5185\u7F6E\u8272\u677F\u6587\u4EF6");
                return;
              }
              try {
                const url = resolveHostAssetUrl(resolveVitoolRoot(manager), preset.file, win);
                const res = await win.fetch(url);
                if (!res?.ok) throw new Error("fetch_failed");
                const data = await res.json();
                if (data?.type !== "nalvitool-palette" || !data.PaletteName || !Array.isArray(data.PaletteColors)) {
                  throw new Error("invalid_palette");
                }
                const latest = loadPaletteStore();
                const cleanColors = data.PaletteColors.filter((c) => c && c.name && c.value).map((c) => ({ name: String(c.name), value: String(c.value) }));
                latest.library[String(data.PaletteName)] = cleanColors;
                savePaletteStore(String(data.PaletteName), latest.library);
                render();
                showFeedback(`\u5DF2\u52A0\u8F7D ${data.PaletteName}`);
              } catch {
                showFeedback("\u5F53\u524D\u73AF\u5883\u672A\u627E\u5230\u5185\u7F6E\u8272\u677F\u6587\u4EF6");
              }
            });
            dropdown.appendChild(btn);
          });
        }
        if (!canCustom) return;
        const divider = doc.createElement("div");
        divider.className = "cgowm-palette-menu-divider";
        dropdown.appendChild(divider);
        const addMenuAction = (label, handler) => {
          const btn = doc.createElement("button");
          btn.type = "button";
          btn.className = "cgowm-palette-menu-item cgowm-palette-menu-action";
          btn.textContent = label;
          btn.addEventListener("click", (event) => {
            event.stopPropagation();
            dropdown.hidden = true;
            handler();
          });
          dropdown.appendChild(btn);
        };
        addMenuAction("\u65B0\u5EFA\u8272\u677F\u2026", async () => {
          const nextName = await manager.dialogApi.prompt("\u8BF7\u8F93\u5165\u65B0\u8272\u677F\u540D\u79F0\uFF1A", {
            title: "\u65B0\u5EFA\u8272\u677F",
            placeholder: "\u4F8B\u5982\uFF1A\u4E0A\u6D77\u5730\u94C1 / \u81EA\u5B9A\u4E49\u8272\u677F"
          });
          const clean = nextName?.trim();
          if (!clean) return;
          if (!store.library[clean]) {
            store.library[clean] = [];
          }
          savePaletteStore(clean, store.library);
          render();
        });
        addMenuAction("\u5BFC\u5165 JSON\u2026", () => {
          const input = doc.createElement("input");
          input.type = "file";
          input.accept = ".json";
          input.addEventListener("change", (e) => {
            const file = e.target.files?.[0];
            if (!file || typeof win.FileReader === "undefined") return;
            const reader = new win.FileReader();
            reader.onload = async (ev) => {
              try {
                const data = JSON.parse(String(ev.target?.result || ""));
                if (data.type !== "nalvitool-palette" || !data.PaletteName || !Array.isArray(data.PaletteColors)) {
                  await manager.dialogApi.alert("\u65E0\u6548\u7684\u8272\u677F JSON \u683C\u5F0F\uFF08\u9700\u4E3A nalvitool-palette\uFF09\u3002", { title: "\u5BFC\u5165\u5931\u8D25" });
                  return;
                }
                store.library[String(data.PaletteName)] = data.PaletteColors.map((c) => ({
                  name: String(c.name || ""),
                  value: String(c.value || "")
                })).filter((c) => c.name && c.value);
                savePaletteStore(String(data.PaletteName), store.library);
                render();
                showFeedback(`\u5DF2\u5BFC\u5165 ${data.PaletteName}`);
              } catch {
                await manager.dialogApi.alert("\u5BFC\u5165\u5931\u8D25\uFF1AJSON \u683C\u5F0F\u9519\u8BEF\u3002", { title: "\u5BFC\u5165\u5931\u8D25" });
              }
            };
            reader.readAsText(file);
          });
          input.click();
        });
        addMenuAction("\u5BFC\u51FA JSON", () => {
          const payload = {
            type: "nalvitool-palette",
            PaletteName: store.activeName,
            PaletteColors: store.currentColors
          };
          const blob = new win.Blob([JSON.stringify(payload, null, 2)], { type: "application/json" });
          const url = win.URL.createObjectURL(blob);
          const link = doc.createElement("a");
          link.href = url;
          link.download = `Palette_${store.activeName}.json`;
          doc.body.appendChild(link);
          link.click();
          link.remove();
          win.URL.revokeObjectURL(url);
        });
      }
      function openAddColorDialog() {
        const form = doc.createElement("form");
        form.className = "cgowm-palette-add-form";
        form.innerHTML = `
        <div class="cgowm-palette-field">
          <label>\u989C\u8272\u540D\u79F0</label>
          <input type="text" class="cgowm-dialog-input" id="cgowm-pal-name" placeholder="\u8BF7\u8F93\u5165\u540D\u79F0\u2026" required>
        </div>
        <div class="cgowm-palette-field">
          <label>Hex \u8272\u503C</label>
          <input type="text" class="cgowm-dialog-input" id="cgowm-pal-hex" placeholder="#008E9C" required>
        </div>
        <div class="cgowm-dialog-actions">
          <button type="button" class="cgowm-dialog-button cgowm-dialog-cancel">\u53D6\u6D88</button>
          <button type="submit" class="cgowm-dialog-button cgowm-dialog-confirm">\u786E\u5B9A</button>
        </div>
      `;
        const dialogInst = manager.dialogApi.dialog({
          panelId: "cgowm-palette-add-color",
          title: "\u6DFB\u52A0\u65B0\u989C\u8272",
          icon: "palette",
          className: "cgowm-subdialog-window",
          width: 340,
          minWidth: 280,
          modal: true,
          destroyOnClose: true,
          closeOnEscape: true,
          closeOnOverlay: true,
          zGroup: "dialog",
          content: form
        });
        const nameInput = form.querySelector("#cgowm-pal-name");
        const hexInput = form.querySelector("#cgowm-pal-hex");
        const cancelBtn = form.querySelector(".cgowm-dialog-cancel");
        cancelBtn?.addEventListener("click", () => dialogInst.close());
        form.addEventListener("submit", async (event) => {
          event.preventDefault();
          const name = nameInput?.value?.trim() || "";
          let hex = hexInput?.value?.trim() || "";
          if (!name || !hex) {
            await manager.dialogApi.alert("\u8BF7\u586B\u5199\u989C\u8272\u540D\u79F0\u4E0E Hex \u8272\u503C\u3002", { title: "\u63D0\u793A" });
            return;
          }
          if (!hex.startsWith("#")) hex = `#${hex}`;
          if (!/^#([0-9a-fA-F]{3,4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(hex)) {
            await manager.dialogApi.alert("\u8BF7\u8F93\u5165\u6709\u6548\u7684 Hex \u8272\u503C\uFF08\u5982 #C23A30\uFF09\u3002", { title: "\u683C\u5F0F\u9519\u8BEF" });
            return;
          }
          store = loadPaletteStore();
          const nextList = [...store.currentColors, { name, value: hex }];
          store.library[store.activeName] = nextList;
          savePaletteStore(store.activeName, store.library);
          dialogInst.close();
          render();
        });
        win.requestAnimationFrame?.(() => nameInput?.focus?.());
      }
      addBtn.addEventListener("click", () => openAddColorDialog());
      editBtn.addEventListener("click", async () => {
        const hasCustom = store.currentColors.some((c) => !isOriginalColor(c));
        if (!isEditMode && !hasCustom) {
          await manager.dialogApi.alert("\u5F53\u524D\u8272\u677F\u6CA1\u6709\u53EF\u7F16\u8F91\u5220\u9664\u7684\u81EA\u5B9A\u4E49\u989C\u8272\u3002", { title: "\u63D0\u793A" });
          return;
        }
        isEditMode = !isEditMode;
        render();
      });
      manageBtn.addEventListener("click", (event) => {
        event.stopPropagation();
        if (!dropdown.hidden) {
          dropdown.hidden = true;
          return;
        }
        renderManageMenu();
        dropdown.hidden = false;
      });
      const handleDocClick = () => {
        dropdown.hidden = true;
      };
      doc.addEventListener("click", handleDocClick);
      const offData = manager.emitter.on("addonDataChange", (detail) => {
        if (detail?.addonId === "palette") render();
      });
      const handlePerm = () => render();
      win.addEventListener?.("vitool:permissions-updated", handlePerm);
      render();
      return () => {
        if (feedbackTimer) win.clearTimeout(feedbackTimer);
        doc.removeEventListener("click", handleDocClick);
        offData();
        win.removeEventListener?.("vitool:permissions-updated", handlePerm);
      };
    };
  }
  function createJoiningMount(manager) {
    return function mountJoining(container) {
      const doc = manager.documentRef;
      const win = manager.windowRef;
      const passCode = "\u65E5\u7167\u9999\u7089\u751F\u7D2B\u70DF";
      container.replaceChildren();
      const wrap = doc.createElement("div");
      wrap.className = "cgowm-joining-root";
      wrap.innerHTML = `
      <div class="cgowm-joining-lead"><strong>\u626B\u63CF\u4E0B\u65B9\u4E8C\u7EF4\u7801</strong><br>\u52A0\u5165 Central Go \u8BBE\u8BA1\u5668\u4EA4\u6D41\u7FA4</div>
      <div class="cgowm-joining-qr">
        <div class="cgowm-joining-qr-placeholder">\u6B63\u5728\u52A0\u8F7D\u4E8C\u7EF4\u7801\u2026</div>
      </div>
      <div class="cgowm-joining-hint">\u70B9\u51FB\u4E0B\u65B9\u6309\u94AE\u590D\u5236\u8FDB\u7FA4\u9A8C\u8BC1\u53E3\u4EE4</div>
      <button type="button" class="cgowm-joining-copy-btn">\u83B7\u53D6\u8FDB\u7FA4\u53E3\u4EE4</button>
    `;
      const qrBox = wrap.querySelector(".cgowm-joining-qr");
      const copyBtn = wrap.querySelector(".cgowm-joining-copy-btn");
      const qrUrl = resolveHostAssetUrl(resolveVitoolRoot(manager), "docs/qq.svg", win);
      if (typeof win.fetch === "function") {
        win.fetch(qrUrl).then((res) => {
          if (!res.ok) throw new Error("qr_fetch_failed");
          return res.text();
        }).then((svgText) => {
          if (!qrBox?.isConnected) return;
          if (typeof win.DOMParser === "function") {
            const parsed = new win.DOMParser().parseFromString(svgText, "image/svg+xml");
            const svg = parsed.querySelector("svg");
            if (svg && !parsed.querySelector("parsererror")) {
              const imported = doc.importNode(svg, true);
              imported.style.width = "100%";
              imported.style.height = "100%";
              imported.style.display = "block";
              qrBox.replaceChildren(imported);
              return;
            }
          }
          const img = doc.createElement("img");
          img.src = qrUrl;
          img.alt = "QQ\u4EA4\u6D41\u7FA4\u4E8C\u7EF4\u7801";
          qrBox.replaceChildren(img);
        }).catch(() => {
          if (!qrBox?.isConnected) return;
          qrBox.innerHTML = `<div class="cgowm-joining-fallback">\u52A0\u7FA4\u53E3\u4EE4\uFF1A<strong>${passCode}</strong></div>`;
        });
      }
      let copyTimer = null;
      copyBtn?.addEventListener("click", async () => {
        try {
          const copied = await writeClipboardText(win, passCode);
          if (!copied) throw new Error("clipboard_unavailable");
          copyBtn.textContent = `${passCode} \u5DF2\u590D\u5236`;
          copyBtn.classList.add("is-copied");
          if (copyTimer) win.clearTimeout(copyTimer);
          copyTimer = win.setTimeout(() => {
            copyBtn.textContent = "\u83B7\u53D6\u8FDB\u7FA4\u53E3\u4EE4";
            copyBtn.classList.remove("is-copied");
          }, 3e3);
        } catch {
          await manager.dialogApi.alert(`\u8BF7\u624B\u52A8\u590D\u5236\u8FDB\u7FA4\u9A8C\u8BC1\u53E3\u4EE4\uFF1A${passCode}`, { title: "\u8FDB\u7FA4\u53E3\u4EE4" });
        }
      });
      container.appendChild(wrap);
      return () => {
        if (copyTimer) win.clearTimeout(copyTimer);
      };
    };
  }
  function getBuiltinAddonDefinitions(manager, options = {}) {
    if (!manager?.addons) throw new TypeError("\u9700\u8981\u6709\u6548\u7684 CgoWindowManager \u5B9E\u4F8B");
    const overrides = options.overrides || {};
    const urls = options.urls || {};
    const definitions = [
      {
        id: "clr",
        name: "\u5317\u4EAC\u5730\u94C1\u8272\u677F\u53C2\u8003",
        shortTitle: "\u6807\u5FD7\u8272",
        description: "\u6807\u51C6\u7EBF\u8DEF\u6807\u5FD7\u8272\u4E0E\u5341\u516D\u8FDB\u5236\u8272\u503C\u53C2\u8003\u8868\uFF08\u8DE8\u5E94\u7528\u53EF\u7528\uFF09",
        category: "ref",
        categoryName: "\u53C2\u8003\u4FE1\u606F",
        icon: "palette",
        hosts: null,
        defaultEnabled: false,
        iframeSrc: () => urls.clr || resolveHostAssetUrl(resolveSiteRoot(manager), "clr/index.html?embed=vitool", manager.windowRef),
        ...overrides.clr,
        window: {
          panelId: "addon-clr",
          defaultWidth: 420,
          defaultHeight: 560,
          minWidth: 280,
          minHeight: 280,
          allowModes: ["float", "sidebar"],
          sidebarSide: "right",
          mobileMode: "sheet",
          ...overrides.clr?.window || {}
        }
      },
      {
        id: "staname",
        name: "\u5317\u4EAC\u5730\u94C1\u7AD9\u540D\u53C2\u8003",
        shortTitle: "\u7AD9\u540D\u8868",
        description: "\u5730\u94C1\u7AD9\u4E2D\u82F1\u6587\u7AD9\u540D\u4E0E\u89C4\u8303\u62FC\u5199\u68C0\u7D22\uFF08\u8DE8\u5E94\u7528\u53EF\u7528\uFF09",
        category: "ref",
        categoryName: "\u53C2\u8003\u4FE1\u606F",
        icon: "table",
        hosts: null,
        defaultEnabled: false,
        iframeSrc: () => urls.staname || resolveHostAssetUrl(resolveSiteRoot(manager), "staname/index.html?embed=vitool", manager.windowRef),
        ...overrides.staname,
        window: {
          panelId: "addon-staname",
          defaultWidth: 420,
          defaultHeight: 560,
          minWidth: 280,
          minHeight: 280,
          allowModes: ["float", "sidebar"],
          sidebarSide: "right",
          mobileMode: "sheet",
          ...overrides.staname?.window || {}
        }
      },
      {
        id: "palette",
        name: "\u8C03\u8272\u677F\u7BA1\u7406\u5668",
        shortTitle: "\u8C03\u8272\u677F",
        description: "\u8DE8\u8F6F\u4EF6\u5171\u4EAB\u81EA\u5B9A\u4E49\u8272\u677F\u5E93\uFF0C\u652F\u6301\u753B\u5E03\u5B9E\u65F6\u6539\u8272\u4E0E\u5FEB\u6377\u53D6\u8272",
        category: "design",
        categoryName: "\u8BBE\u8BA1\u589E\u5F3A",
        icon: "palette",
        hosts: null,
        defaultEnabled: false,
        mount: createPaletteMount(manager, manager.addons),
        ...overrides.palette,
        window: {
          panelId: "addon-palette",
          title: "\u8272\u5F69\u7BA1\u7406\u9762\u677F",
          shortTitle: "\u8C03\u8272\u677F",
          defaultWidth: 300,
          defaultHeight: "auto",
          minWidth: 210,
          minHeight: 160,
          allowModes: ["float", "sidebar"],
          sidebarSide: "right",
          mobileMode: "sheet",
          ...overrides.palette?.window || {}
        }
      },
      {
        id: "joining",
        name: "\u52A0\u5165QQ\u7FA4",
        shortTitle: "\u52A0\u7FA4",
        description: "\u83B7\u53D6\u8BBE\u8BA1\u5DE5\u4F5C\u5BA4\u4EA4\u6D41\u7FA4\u4E8C\u7EF4\u7801\u4E0E\u9A8C\u8BC1\u53E3\u4EE4",
        category: "support",
        categoryName: "\u83B7\u53D6\u652F\u6301",
        icon: "chat",
        hosts: null,
        defaultEnabledHosts: ["vitool", "wall", "stasign", "staline", "project"],
        defaultEnabled: false,
        mount: createJoiningMount(manager),
        ...overrides.joining,
        window: {
          panelId: "addon-joining",
          title: "\u52A0\u5165\u7FA4\u804A",
          shortTitle: "\u52A0\u7FA4",
          defaultWidth: 248,
          defaultHeight: "auto",
          minWidth: 190,
          minHeight: 180,
          allowModes: ["float", "sidebar"],
          sidebarSide: "right",
          mobileMode: "sheet",
          ...overrides.joining?.window || {}
        }
      }
    ];
    if (Array.isArray(options.ids) && options.ids.length > 0) {
      return definitions.filter((item) => options.ids.includes(item.id));
    }
    return definitions;
  }
  function registerBuiltinAddons(manager, options = {}) {
    const definitions = getBuiltinAddonDefinitions(manager, options);
    const registered = manager.addons.registerAddons(definitions);
    if (options.restore !== false && manager.initialized) {
      void manager.addons.syncAll({ openWindows: options.openWindows !== false });
    }
    return registered;
  }

  // vendor/cgo-wm.c1a2b556/constants.js
  var CGOWM_VERSION = "0.1.0";
  var STORAGE_SCHEMA_VERSION = 1;
  var DEFAULT_MOBILE_BREAKPOINT = 640;
  var DEFAULT_HOT_ZONE = 20;
  var DEFAULT_SNAP_THRESHOLD = 10;
  var DEFAULT_SIDEBAR_WIDTH = 280;
  var SIDEBAR_RAIL_WIDTH = 44;
  var MIN_SIDEBAR_WIDTH = 168;
  var MAX_SIDEBAR_WIDTH = 560;
  var DESKTOP_MODES = Object.freeze(["window", "float", "sidebar"]);
  var MOBILE_MODES = Object.freeze(["sheet", "modal", "fullscreen", "embedded", "none"]);
  var ALL_MODES = Object.freeze([...DESKTOP_MODES, ...MOBILE_MODES]);
  var LIFECYCLE_STATES = Object.freeze(["registered", "visible", "minimized", "hidden", "destroyed"]);
  var MINIMIZE_MODES = Object.freeze(["statusbar", "collapse", "hide"]);
  var MOBILE_DETENTS = Object.freeze(["collapsed", "half", "full"]);
  var DEFAULT_CONFIG = Object.freeze({
    mode: "float",
    allowModes: ["float"],
    showTitleBar: true,
    showClose: true,
    showMinimize: true,
    showMaximize: false,
    minimizeMode: "collapse",
    statusBarTarget: "#status-bar .status-right, #status-bar .status-right",
    defaultWidth: 320,
    defaultHeight: "auto",
    dockHeight: "auto",
    minWidth: 240,
    minHeight: 120,
    resizable: true,
    groupable: true,
    defaultPosition: null,
    rememberPosition: true,
    zGroup: "panel",
    mobileMode: "sheet",
    mobileDetents: ["collapsed", "half", "full"],
    mobileDefaultDetent: "half",
    mobileResizable: true,
    mobileShowTitleBar: true,
    mobileGrabber: true,
    mobileAlwaysAvailable: false,
    mobileGroup: "primary",
    mobileSlot: "pill",
    sidebarSide: "left",
    shortTitle: "",
    badge: "",
    unavailable: false
  });
  var Z_GROUP_BASE = Object.freeze({
    panel: 1e3,
    sidebar: 9e3,
    overlay: 1e4,
    dialog: 12e3,
    snap: 99999
  });

  // vendor/cgo-wm.c1a2b556/flags.js
  function readBoolean(value) {
    if (value === true || value === "1" || value === "true") return true;
    if (value === false || value === "0" || value === "false") return false;
    return null;
  }
  function resolveCgoWmFlag(componentId, options = {}) {
    const windowRef = options.window || globalThis.window;
    const flags = options.flags || windowRef?.__CGOWM_FLAGS__ || {};
    const componentKey = `component:${componentId}`;
    const killSwitch = readBoolean(flags.killSwitch);
    if (killSwitch === true) return false;
    const configured = readBoolean(flags[componentKey] ?? flags.components?.[componentId]);
    if (configured !== null) return configured;
    const isProduction = options.production ?? flags.production ?? false;
    if (!isProduction && windowRef) {
      const query = new URLSearchParams(windowRef.location?.search || "");
      const queryGlobal = readBoolean(query.get("cgowm"));
      const queryComponent = readBoolean(query.get(`cgowm_${componentId}`));
      if (queryComponent !== null) return queryComponent;
      if (queryGlobal === false) return false;
      try {
        const localComponent = readBoolean(windowRef.localStorage?.getItem(`cgowm_component_${componentId}`));
        if (localComponent !== null) return localComponent;
        const localGlobal = readBoolean(windowRef.localStorage?.getItem("cgowm_enabled"));
        if (queryGlobal === true || localGlobal === true) return true;
      } catch {
        return queryGlobal === true;
      }
    }
    return Boolean(options.defaultEnabled ?? flags.defaultEnabled ?? false);
  }
  function runWithCgoWmFallback({ componentId, createNew, createLegacy, options }) {
    if (!resolveCgoWmFlag(componentId, options)) return createLegacy();
    try {
      const result = createNew();
      if (!result) throw new Error("CGoWM \u65B0\u5B9E\u73B0\u672A\u8FD4\u56DE\u5B9E\u4F8B");
      return result;
    } catch (error) {
      const windowRef = options?.window || globalThis.window;
      try {
        windowRef?.dispatchEvent(new windowRef.CustomEvent("cgowm:error", {
          detail: { componentId, phase: "fallback", code: "new_path_failed", message: error.message }
        }));
      } catch {
      }
      return createLegacy(error);
    }
  }

  // vendor/cgo-wm.c1a2b556/sanitize.js
  var ALLOWED_TAGS = /* @__PURE__ */ new Set([
    "svg",
    "g",
    "path",
    "circle",
    "ellipse",
    "rect",
    "line",
    "polyline",
    "polygon",
    "title",
    "desc",
    "defs",
    "lineargradient",
    "radialgradient",
    "stop",
    "clippath",
    "mask",
    "use"
  ]);
  var ALLOWED_ATTRIBUTES = /* @__PURE__ */ new Set([
    "viewbox",
    "width",
    "height",
    "x",
    "y",
    "x1",
    "x2",
    "y1",
    "y2",
    "cx",
    "cy",
    "r",
    "rx",
    "ry",
    "d",
    "points",
    "fill",
    "fill-opacity",
    "stroke",
    "stroke-width",
    "stroke-linecap",
    "stroke-linejoin",
    "stroke-opacity",
    "opacity",
    "transform",
    "preserveaspectratio",
    "role",
    "aria-hidden",
    "aria-label",
    "focusable",
    "id",
    "offset",
    "stop-color",
    "stop-opacity",
    "clip-path",
    "mask",
    "href",
    "xlink:href"
  ]);
  var SAFE_COLOR_OR_REFERENCE = /^(?:none|currentColor|transparent|#[0-9a-f]{3,8}|rgba?\([\d\s.,%]+\)|hsla?\([\d\s.,%deg]+\)|url\(#[a-zA-Z0-9_.:-]+\))$/i;
  function isSafeAttribute(name, value) {
    const lowerName = name.toLowerCase();
    if (!ALLOWED_ATTRIBUTES.has(lowerName) || lowerName.startsWith("on")) return false;
    if (lowerName === "href" || lowerName === "xlink:href") return /^#[a-zA-Z0-9_.:-]+$/.test(value);
    if (["fill", "stroke", "stop-color", "clip-path", "mask"].includes(lowerName)) {
      return SAFE_COLOR_OR_REFERENCE.test(value.trim());
    }
    return !/javascript:|data:text\/html|<|>/i.test(value);
  }
  function createSanitizedSvg(documentRef, markup) {
    if (!documentRef?.defaultView?.DOMParser || typeof markup !== "string" || markup.length > 5e4) return null;
    const parser = new documentRef.defaultView.DOMParser();
    const parsed = parser.parseFromString(markup, "image/svg+xml");
    const root = parsed.documentElement;
    if (!root || root.localName.toLowerCase() !== "svg" || parsed.querySelector("parsererror")) return null;
    for (const element of [...root.querySelectorAll("*"), root]) {
      const tagName = element.localName.toLowerCase();
      if (!ALLOWED_TAGS.has(tagName)) {
        element.remove();
        continue;
      }
      for (const attribute of [...element.attributes]) {
        if (!isSafeAttribute(attribute.name, attribute.value)) element.removeAttribute(attribute.name);
      }
    }
    const imported = documentRef.importNode(root, true);
    imported.setAttribute("aria-hidden", "true");
    imported.setAttribute("focusable", "false");
    return imported;
  }
  function appendSafeVisual(container, value, options = {}) {
    if (!container || !value) return false;
    const documentRef = container.ownerDocument;
    if (typeof value === "string" && value.trim().startsWith("<svg")) {
      const svg = createSanitizedSvg(documentRef, value);
      if (!svg) return false;
      container.replaceChildren(svg);
      return true;
    }
    if (options.iconElementFactory && typeof value === "string") {
      const icon = options.iconElementFactory(value, documentRef);
      if (icon) {
        container.replaceChildren(icon);
        return true;
      }
    }
    return false;
  }

  // vendor/cgo-wm.c1a2b556/utils.js
  var IDENTIFIER_PATTERN = /^[a-zA-Z0-9][a-zA-Z0-9._-]{0,127}$/;
  function assertIdentifier(value, name) {
    if (typeof value !== "string" || !IDENTIFIER_PATTERN.test(value)) {
      throw new TypeError(`${name} \u5FC5\u987B\u662F 1-128 \u4F4D\u5B89\u5168\u6807\u8BC6\u7B26`);
    }
    return value;
  }
  function makeWindowKey(programId, panelId) {
    return `${assertIdentifier(programId, "programId")}:${assertIdentifier(panelId, "panelId")}`;
  }
  function clamp(value, min, max) {
    const numeric = Number(value);
    if (!Number.isFinite(numeric)) return min;
    return Math.min(Math.max(numeric, min), max);
  }
  function normalizeConfig(input = {}, host = {}) {
    const programId = assertIdentifier(input.programId || host.programId || host.hostId || "cgo", "programId");
    const panelId = assertIdentifier(input.panelId || input.id, "panelId");
    const allowModes = Array.isArray(input.allowModes) ? [...new Set(input.allowModes.filter((mode2) => DESKTOP_MODES.includes(mode2)))] : [...DEFAULT_CONFIG.allowModes];
    if (!allowModes.length) allowModes.push("float");
    let mode = ALL_MODES.includes(input.mode) ? input.mode : DEFAULT_CONFIG.mode;
    if (!DESKTOP_MODES.includes(mode) || !allowModes.includes(mode)) mode = allowModes[0];
    if (mode === "window" && host.environment !== "desktop") mode = allowModes.includes("float") ? "float" : allowModes[0];
    const mobileMode = MOBILE_MODES.includes(input.mobileMode) ? input.mobileMode : DEFAULT_CONFIG.mobileMode;
    const mobileDetents = Array.isArray(input.mobileDetents) ? MOBILE_DETENTS.filter((detent) => input.mobileDetents.includes(detent)) : [...DEFAULT_CONFIG.mobileDetents];
    if (!mobileDetents.length && mobileMode === "sheet") mobileDetents.push("half");
    const mobileDefaultDetent = mobileDetents.includes(input.mobileDefaultDetent) ? input.mobileDefaultDetent : mobileDetents.includes(DEFAULT_CONFIG.mobileDefaultDetent) ? DEFAULT_CONFIG.mobileDefaultDetent : mobileDetents[0] || null;
    const minimizeMode = MINIMIZE_MODES.includes(input.minimizeMode) ? input.minimizeMode : DEFAULT_CONFIG.minimizeMode;
    const minHeight = clamp(input.minHeight ?? DEFAULT_CONFIG.minHeight, 48, 2e3);
    const rawDefaultHeight = input.defaultHeight ?? DEFAULT_CONFIG.defaultHeight;
    const defaultHeight = rawDefaultHeight === "auto" || !Number.isFinite(Number(rawDefaultHeight)) ? "auto" : clamp(rawDefaultHeight, minHeight, 4e3);
    const autoHeight = input.autoHeight !== void 0 ? Boolean(input.autoHeight) : defaultHeight === "auto";
    const rawDockHeight = input.dockHeight ?? DEFAULT_CONFIG.dockHeight;
    const dockHeight = rawDockHeight === "auto" || !Number.isFinite(Number(rawDockHeight)) ? "auto" : clamp(rawDockHeight, minHeight, 4e3);
    const desktopPresentation = ["modal", "fullscreen", "embedded"].includes(input.desktopPresentation) ? input.desktopPresentation : null;
    const groupable = input.groupable !== false && !desktopPresentation;
    const mobileAlwaysAvailable = Boolean(input.mobileAlwaysAvailable);
    const mobileGroup = input.mobileGroup === "addon" ? "addon" : "primary";
    const mobileSlot = input.mobileSlot === "action" ? "action" : "pill";
    const badge = typeof input.badge === "string" ? input.badge.trim() : "";
    const unavailable = Boolean(input.unavailable);
    return {
      ...DEFAULT_CONFIG,
      ...input,
      programId,
      panelId,
      key: makeWindowKey(programId, panelId),
      mode,
      allowModes,
      mobileMode,
      mobileDetents,
      mobileDefaultDetent,
      mobileAlwaysAvailable,
      mobileGroup,
      mobileSlot,
      badge,
      unavailable,
      desktopPresentation,
      minimizeMode,
      groupable,
      defaultHeight,
      autoHeight,
      dockHeight,
      defaultWidth: clamp(input.defaultWidth ?? DEFAULT_CONFIG.defaultWidth, 120, 4e3),
      minWidth: clamp(input.minWidth ?? DEFAULT_CONFIG.minWidth, 120, 2e3),
      minHeight,
      mobileBreakpoint: clamp(host.mobileBreakpoint ?? DEFAULT_MOBILE_BREAKPOINT, 320, 1280)
    };
  }
  function resolveEffectiveMode(config, viewportWidth) {
    if (viewportWidth <= config.mobileBreakpoint) return config.mobileMode;
    return config.mode;
  }
  function isElement(value) {
    return Boolean(value && typeof value === "object" && value.nodeType === 1);
  }
  function normalizeContent(content) {
    if (!content) return { kind: "empty" };
    if (isElement(content)) return { kind: "element", element: content };
    if (typeof content === "string") return { kind: "iframe", src: content };
    if (content.kind === "element" && isElement(content.element)) return content;
    if (content.kind === "factory" && typeof content.mount === "function") return content;
    if (content.kind === "iframe" && typeof content.src === "string") return content;
    throw new TypeError("content \u5FC5\u987B\u662F HTMLElement\u3001iframe \u914D\u7F6E\u6216 mount \u5DE5\u5382");
  }
  function safeCssLength(value, fallback = "auto") {
    if (value === "auto") return "auto";
    const numeric = Number(value);
    return Number.isFinite(numeric) && numeric >= 0 ? `${numeric}px` : fallback;
  }
  function getFocusableElements(root) {
    if (!root?.querySelectorAll) return [];
    return [...root.querySelectorAll(
      'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])'
    )].filter((element) => !element.hidden && element.getAttribute("aria-hidden") !== "true");
  }

  // vendor/cgo-wm.c1a2b556/addons.js
  var CATEGORY_ORDER = ["ref", "design", "master", "support", "export", "other"];
  var DEFAULT_CATEGORY_NAMES = {
    ref: "\u53C2\u8003\u4FE1\u606F",
    design: "\u8BBE\u8BA1\u589E\u5F3A",
    master: "\u542F\u5143\u72EC\u5360",
    support: "\u83B7\u53D6\u652F\u6301",
    export: "\u8BD5\u9A8C\u529F\u80FD",
    other: "\u6269\u5C55\u5DE5\u5177"
  };
  function makeAddonEnabledStorageKey(hostId) {
    return `cgowm:v${STORAGE_SCHEMA_VERSION}:${hostId}:addons:enabled`;
  }
  function makeGlobalAddonDataStorageKey(addonId) {
    return `cgowm:v${STORAGE_SCHEMA_VERSION}:global:addon:${addonId}:data`;
  }
  function readJson(storage, key) {
    if (!storage || !key) return null;
    try {
      const raw = storage.getItem(key);
      return raw ? JSON.parse(raw) : null;
    } catch {
      return null;
    }
  }
  function writeJson(storage, key, value) {
    if (!storage || !key) return false;
    try {
      storage.setItem(key, JSON.stringify(value));
      return true;
    } catch {
      return false;
    }
  }
  var CgoAddonManager = class {
    constructor(manager) {
      this.manager = manager;
      this.registry = /* @__PURE__ */ new Map();
      this.enabledIds = /* @__PURE__ */ new Set();
      this.hasExplicitSavedEnabled = false;
      this.enabledStateLoaded = false;
      this.capabilities = /* @__PURE__ */ new Map();
      this.scriptPromises = /* @__PURE__ */ new Map();
      this.windowKeys = /* @__PURE__ */ new Map();
      this.activeDialog = null;
      this.listenersBound = false;
      this.boundPermUpdate = () => this.handleEnvironmentChange();
      this.boundStorage = (event) => this.handleStorageEvent(event);
    }
    getHostId() {
      return this.manager.host?.hostId || "cgo";
    }
    getProgramId() {
      return this.manager.host?.programId || this.getHostId();
    }
    bindHostListeners() {
      if (this.listenersBound) return;
      const win = this.manager.windowRef;
      if (!win?.addEventListener) return;
      this.listenersBound = true;
      win.addEventListener("vitool:permissions-updated", this.boundPermUpdate);
      win.addEventListener("storage", this.boundStorage);
    }
    handleStorageEvent(event) {
      const key = event?.key;
      if (!key) return;
      const globalPrefix = `cgowm:v${STORAGE_SCHEMA_VERSION}:global:addon:`;
      if (key.startsWith(globalPrefix) && key.endsWith(":data")) {
        const addonId = key.slice(globalPrefix.length, -":data".length);
        this.manager.emitter.emit("addonDataChange", { addonId, external: true });
        return;
      }
      if (key === makeAddonEnabledStorageKey(this.getHostId())) {
        this.enabledStateLoaded = false;
        this.loadEnabledState();
        this.syncAll({ openWindows: true });
        this.manager.emitter.emit("addonChange", { external: true });
      }
    }
    async handleEnvironmentChange() {
      await this.syncAll({ openWindows: false });
      this.refreshModalContent();
      this.manager.emitter.emit("addonChange", { permissionsUpdated: true });
    }
    loadEnabledState() {
      if (this.enabledStateLoaded) return this.enabledIds;
      this.enabledStateLoaded = true;
      const storage = this.manager.storage;
      const hostId = this.getHostId();
      const newKey = makeAddonEnabledStorageKey(hostId);
      const saved = readJson(storage, newKey);
      if (Array.isArray(saved)) {
        this.enabledIds = new Set(saved.filter((id) => typeof id === "string" && id));
        this.hasExplicitSavedEnabled = true;
        return this.enabledIds;
      }
      const legacyPrefix = this.manager.host?.addonLegacyPrefix || `${hostId}_`;
      const legacySaved = readJson(storage, `${legacyPrefix}enabled_plugins`);
      if (Array.isArray(legacySaved)) {
        this.enabledIds = new Set(legacySaved.filter((id) => typeof id === "string" && id));
        this.hasExplicitSavedEnabled = true;
        writeJson(storage, newKey, [...this.enabledIds]);
        return this.enabledIds;
      }
      this.hasExplicitSavedEnabled = false;
      return this.enabledIds;
    }
    persistEnabledState() {
      if (!this.manager.storage) return false;
      this.hasExplicitSavedEnabled = true;
      return writeJson(this.manager.storage, makeAddonEnabledStorageKey(this.getHostId()), [...this.enabledIds]);
    }
    matchesHost(manifest, targetHostId = this.getHostId()) {
      if (!manifest) return false;
      if (!manifest.hosts || manifest.hosts === "all") return true;
      if (Array.isArray(manifest.hosts)) {
        if (manifest.hosts.length === 0 || manifest.hosts.includes("*")) return true;
        return manifest.hosts.includes(targetHostId);
      }
      return true;
    }
    canViewAddon(manifest, targetHostId = this.getHostId()) {
      if (!manifest || !this.matchesHost(manifest, targetHostId)) return false;
      const win = this.manager.windowRef;
      const permClient = win?.PermissionClient;
      const permKey = manifest.permissions?.view || `plugin.${manifest.id}.view`;
      if (permClient && typeof permClient.canView === "function" && !permClient.canView(permKey)) {
        return false;
      }
      if (manifest.primeOnly && !win?.isPrimeMode && !permClient) {
        return false;
      }
      if (typeof manifest.canView === "function" && !manifest.canView(this.manager)) {
        return false;
      }
      return true;
    }
    canUseAddon(manifest, targetHostId = this.getHostId()) {
      if (!this.canViewAddon(manifest, targetHostId)) return false;
      const win = this.manager.windowRef;
      const permClient = win?.PermissionClient;
      const permKey = manifest.permissions?.use || `plugin.${manifest.id}.use`;
      if (permClient && typeof permClient.canUse === "function" && !permClient.canUse(permKey)) {
        return false;
      }
      if (manifest.primeOnly && !win?.isPrimeMode && !permClient) {
        return false;
      }
      if (typeof manifest.canUse === "function" && !manifest.canUse(this.manager)) {
        return false;
      }
      return true;
    }
    isDefaultEnabledForHost(manifest, hostId = this.getHostId()) {
      if (!manifest) return false;
      if (Array.isArray(manifest.defaultEnabledHosts)) {
        return manifest.defaultEnabledHosts.includes(hostId);
      }
      return Boolean(manifest.defaultEnabled);
    }
    normalizeManifest(raw = {}) {
      if (!raw || typeof raw.id !== "string" || !raw.id.trim()) {
        throw new TypeError("\u52A0\u8F7D\u9879\u5FC5\u987B\u5305\u542B\u975E\u7A7A\u5B57\u7B26\u4E32 id");
      }
      const id = raw.id.trim();
      const category = CATEGORY_ORDER.includes(raw.category) ? raw.category : "other";
      return {
        ...raw,
        id,
        name: raw.name || id,
        shortTitle: raw.shortTitle || raw.name || id,
        description: raw.description || "",
        category,
        categoryName: raw.categoryName || DEFAULT_CATEGORY_NAMES[category] || "\u6269\u5C55\u5DE5\u5177",
        icon: raw.icon || "plugin",
        hosts: raw.hosts ?? null,
        defaultEnabled: Boolean(raw.defaultEnabled),
        defaultEnabledHosts: Array.isArray(raw.defaultEnabledHosts) ? [...raw.defaultEnabledHosts] : null,
        primeOnly: Boolean(raw.primeOnly),
        permissions: raw.permissions ? { ...raw.permissions } : null,
        window: raw.window ? { ...raw.window } : {}
      };
    }
    registerAddon(rawManifest) {
      const manifest = this.normalizeManifest(rawManifest);
      const existing = this.registry.get(manifest.id);
      const merged = existing ? {
        ...existing,
        ...manifest,
        window: { ...existing.window || {}, ...manifest.window || {} }
      } : manifest;
      this.registry.set(merged.id, merged);
      this.bindHostListeners();
      this.loadEnabledState();
      if (!this.hasExplicitSavedEnabled && this.matchesHost(merged) && this.isDefaultEnabledForHost(merged)) {
        this.enabledIds.add(merged.id);
      }
      return merged;
    }
    registerAddons(list = []) {
      if (!Array.isArray(list)) return [];
      return list.map((item) => this.registerAddon(item));
    }
    unregisterAddon(id) {
      const key = this.windowKeys.get(id);
      if (key) {
        this.manager.destroy(key);
        this.windowKeys.delete(id);
      }
      this.enabledIds.delete(id);
      return this.registry.delete(id);
    }
    getAddon(id) {
      return this.registry.get(id) || null;
    }
    listAddons({ includeHidden = false, hostId = this.getHostId() } = {}) {
      this.loadEnabledState();
      const items = [];
      for (const manifest of this.registry.values()) {
        if (!this.matchesHost(manifest, hostId)) continue;
        const canView = this.canViewAddon(manifest, hostId);
        if (!includeHidden && !canView) continue;
        const canUse = this.canUseAddon(manifest, hostId);
        items.push({
          ...manifest,
          enabled: this.enabledIds.has(manifest.id),
          canView,
          canUse,
          isCrossApp: !manifest.hosts || Array.isArray(manifest.hosts) && manifest.hosts.length > 1,
          windowKey: this.getWindowKey(manifest.id)
        });
      }
      return items;
    }
    isEnabled(id) {
      this.loadEnabledState();
      return this.enabledIds.has(id);
    }
    resolveWindowPanelId(manifest) {
      return manifest?.window?.panelId || `addon-${manifest.id}`;
    }
    getWindowKey(id) {
      const known = this.windowKeys.get(id);
      if (known) return known;
      const manifest = this.registry.get(id);
      if (!manifest) return null;
      const programId = manifest.window?.programId || this.getProgramId();
      const panelId = this.resolveWindowPanelId(manifest);
      return makeWindowKey(programId, panelId);
    }
    getWindowInstance(id) {
      const key = this.getWindowKey(id);
      if (key) {
        const inst = this.manager.get(key);
        if (inst) return inst;
      }
      const legacyKey = makeWindowKey(this.getProgramId(), id);
      return this.manager.get(legacyKey) || null;
    }
    listEnabledWindowInstances() {
      this.loadEnabledState();
      const instances = [];
      for (const manifest of this.registry.values()) {
        if (!this.enabledIds.has(manifest.id)) continue;
        if (!this.canViewAddon(manifest) || !this.canUseAddon(manifest)) continue;
        const inst = this.getWindowInstance(manifest.id);
        if (inst && inst.state.lifecycle !== "destroyed") {
          instances.push({ manifest, instance: inst });
        }
      }
      return instances;
    }
    loadScript(scriptUrl) {
      if (!scriptUrl) return Promise.resolve();
      const doc = this.manager.documentRef;
      const existingScript = [...doc.querySelectorAll("script")].find((el) => {
        const src = el.getAttribute("src") || "";
        return src === scriptUrl || src.includes(scriptUrl);
      });
      if (existingScript) return Promise.resolve();
      if (this.scriptPromises.has(scriptUrl)) return this.scriptPromises.get(scriptUrl);
      const promise = new Promise((resolve, reject) => {
        const script = doc.createElement("script");
        script.src = scriptUrl;
        script.onload = () => resolve();
        script.onerror = (err) => {
          this.scriptPromises.delete(scriptUrl);
          reject(err);
        };
        doc.body.appendChild(script);
      });
      this.scriptPromises.set(scriptUrl, promise);
      return promise;
    }
    computeDefaultFloatPosition(width = 340, height = 420) {
      const workArea = this.manager.getWorkArea();
      const numericW = Number(width) || 340;
      const numericH = Number.isFinite(Number(height)) ? Number(height) : 340;
      const idx = this.windowKeys.size;
      const step = idx % 5 * 24;
      const rightBound = Math.min(workArea.right, workArea.viewportWidth) - numericW - 18 - step;
      const x = Math.max(workArea.left + 14, rightBound);
      const y = Math.max(workArea.top + 14, Math.min(workArea.top + 20 + step, workArea.bottom - Math.min(numericH, 220)));
      return { x: Math.round(x), y: Math.round(y) };
    }
    ensureAddonWindow(manifest) {
      if (!this.manager.initialized) return null;
      if (manifest.scriptUrl && !manifest.mount && !manifest.iframeSrc) {
        return this.getWindowInstance(manifest.id);
      }
      const panelId = this.resolveWindowPanelId(manifest);
      const programId = manifest.window?.programId || this.getProgramId();
      const key = makeWindowKey(programId, panelId);
      this.windowKeys.set(manifest.id, key);
      const existing = this.manager.get(key);
      if (existing && existing.state.lifecycle !== "destroyed") return existing;
      let content = null;
      if (manifest.iframeSrc) {
        const rawSrc = typeof manifest.iframeSrc === "function" ? manifest.iframeSrc(this.manager) : manifest.iframeSrc;
        content = {
          kind: "iframe",
          src: rawSrc,
          title: manifest.name,
          loading: "lazy",
          sandbox: manifest.sandbox || "allow-forms allow-scripts allow-same-origin allow-downloads allow-popups"
        };
      } else if (typeof manifest.mount === "function") {
        content = {
          kind: "factory",
          mount: (container, context) => manifest.mount(container, { ...context, addon: manifest, addonManager: this }),
          unmount: typeof manifest.unmount === "function" ? (container, context) => manifest.unmount(container, { ...context, addon: manifest, addonManager: this }) : void 0
        };
      } else if (manifest.window?.content) {
        content = manifest.window.content;
      }
      const winCfg = manifest.window || {};
      const isIframe = Boolean(manifest.iframeSrc || content?.kind === "iframe");
      const width = winCfg.defaultWidth || winCfg.width || 340;
      const height = winCfg.defaultHeight ?? winCfg.height ?? (isIframe ? 520 : "auto");
      const defaultPosition = winCfg.defaultPosition || this.computeDefaultFloatPosition(width, height);
      const instance = this.manager.register({
        programId,
        panelId,
        elementId: winCfg.elementId || `cgowm-addon-${manifest.id}`,
        className: ["cgowm-addon-window", winCfg.className || ""].filter(Boolean).join(" "),
        title: winCfg.title || manifest.name,
        shortTitle: winCfg.shortTitle || manifest.shortTitle || manifest.name,
        icon: winCfg.icon || manifest.icon || "plugin",
        mode: winCfg.mode || "float",
        allowModes: winCfg.allowModes || ["float", "sidebar"],
        sidebarSide: winCfg.sidebarSide || "right",
        minimizeMode: "collapse",
        mobileMode: winCfg.mobileMode || "sheet",
        mobileGroup: "addon",
        mobileAlwaysAvailable: false,
        resizable: winCfg.resizable !== false,
        groupable: winCfg.groupable !== false,
        showClose: winCfg.showClose !== false,
        showMinimize: winCfg.showMinimize !== false,
        defaultWidth: width,
        defaultHeight: height,
        minWidth: winCfg.minWidth || 240,
        minHeight: winCfg.minHeight || 160,
        defaultPosition,
        rememberPosition: winCfg.rememberPosition !== false,
        restoreStateOnRegister: false,
        content
      });
      return instance;
    }
    async activateAddon(manifest, { openWindow = true, focusMobile = false, interactive = false } = {}) {
      if (!this.manager.initialized || !manifest) return null;
      if (!this.canViewAddon(manifest) || !this.canUseAddon(manifest)) return null;
      if (manifest.scriptUrl) {
        try {
          await this.loadScript(manifest.scriptUrl);
        } catch (error) {
          this.manager.reportError(error, { phase: "addonScriptLoad", key: manifest.id });
          return null;
        }
      }
      const instance = this.ensureAddonWindow(manifest);
      try {
        await manifest.onEnable?.(this.manager, instance);
      } catch (error) {
        this.manager.reportError(error, { phase: "addonEnable", key: manifest.id });
      }
      if (openWindow && instance && instance.state.lifecycle !== "destroyed") {
        const hasSaved = this.manager.hasPersistedState(instance.key);
        const savedLife = hasSaved ? instance.savedLifecycle || instance.state.lifecycle : null;
        if (interactive || focusMobile) {
          instance.open({ focusMobile: true });
          if (instance.state.lifecycle === "minimized") instance.restore();
          if (instance.state.effectiveMode === "sidebar") {
            this.manager.focusSidebarPanel?.(instance.key, { expandIfMinimized: true });
          }
          instance.bringToFront();
        } else if (!hasSaved) {
          instance.open({ focusMobile: false });
          if (manifest.window?.defaultLifecycle === "minimized") {
            instance.minimize();
          }
        } else if (["visible", "minimized"].includes(savedLife)) {
          const isMin = savedLife === "minimized";
          if (isMin) instance.state.lifecycle = "minimized";
          instance.open({ restoreLifecycle: true, focusMobile: false });
          if (isMin) instance.minimize({ persist: false });
        }
      }
      this.manager.syncMobileDock?.();
      return instance;
    }
    async syncAll({ openWindows = true } = {}) {
      if (!this.manager.initialized) return;
      this.loadEnabledState();
      for (const manifest of this.registry.values()) {
        if (!this.matchesHost(manifest)) continue;
        if (!this.hasExplicitSavedEnabled && this.isDefaultEnabledForHost(manifest)) {
          this.enabledIds.add(manifest.id);
        }
        const permitted = this.canViewAddon(manifest) && this.canUseAddon(manifest);
        const shouldBeActive = this.enabledIds.has(manifest.id) && permitted;
        if (shouldBeActive) {
          await this.activateAddon(manifest, { openWindow: openWindows, focusMobile: false, interactive: false });
        } else {
          const inst = this.getWindowInstance(manifest.id);
          if (inst && !["hidden", "destroyed", "registered"].includes(inst.state.lifecycle)) {
            inst.close();
          }
        }
      }
      this.manager.syncMobileDock?.();
    }
    async restoreEnabledAddons() {
      await this.syncAll({ openWindows: true });
    }
    async enableAddon(id, options = {}) {
      const manifest = this.registry.get(id);
      if (!manifest) return false;
      if (!this.canViewAddon(manifest) || !this.canUseAddon(manifest)) {
        if (options.interactive) {
          await this.manager.dialogApi?.alert?.("\u5F53\u524D\u8D26\u53F7\u6CA1\u6709\u4F7F\u7528\u8BE5\u52A0\u8F7D\u9879\u7684\u6743\u9650\u3002", { title: "\u6743\u9650\u53D7\u9650" });
        }
        return false;
      }
      this.loadEnabledState();
      this.enabledIds.add(id);
      this.persistEnabledState();
      const instance = await this.activateAddon(manifest, {
        openWindow: options.openWindow !== false,
        focusMobile: Boolean(options.focusMobile ?? options.interactive),
        interactive: Boolean(options.interactive ?? true)
      });
      this.refreshModalContent();
      this.manager.emitter.emit("addonChange", { id, enabled: true, manifest, instance });
      return Boolean(instance || !manifest.scriptUrl);
    }
    disableAddon(id) {
      this.loadEnabledState();
      const manifest = this.registry.get(id);
      this.enabledIds.delete(id);
      this.persistEnabledState();
      const instance = this.getWindowInstance(id);
      if (instance && instance.state.lifecycle !== "destroyed") {
        instance.close();
      }
      try {
        manifest?.onDisable?.(this.manager, instance);
      } catch (error) {
        this.manager.reportError(error, { phase: "addonDisable", key: id });
      }
      this.manager.syncMobileDock?.();
      this.refreshModalContent();
      this.manager.emitter.emit("addonChange", { id, enabled: false, manifest, instance });
      return true;
    }
    toggleAddon(id, forceState, options = {}) {
      this.loadEnabledState();
      const target = typeof forceState === "boolean" ? forceState : !this.enabledIds.has(id);
      return target ? this.enableAddon(id, { interactive: true, ...options }) : this.disableAddon(id);
    }
    focusAddon(id) {
      const manifest = this.registry.get(id);
      if (!manifest) return false;
      if (!this.isEnabled(id)) {
        return this.enableAddon(id, { interactive: true, focusMobile: true });
      }
      const inst = this.getWindowInstance(id);
      if (!inst) return false;
      if (this.manager.isUnifiedMobileActive?.()) {
        inst.open({ focusMobile: true });
        this.manager.setActiveMobilePanel?.(inst.key, { expandIfCollapsed: true, persist: true });
        return true;
      }
      if (inst.state.effectiveMode === "sidebar") {
        return this.manager.focusSidebarPanel?.(inst.key, { expandIfMinimized: true }) ?? false;
      }
      inst.open();
      if (inst.state.lifecycle === "minimized") inst.restore();
      inst.bringToFront();
      return true;
    }
    resetAddonsToDefault() {
      this.loadEnabledState();
      if (this.manager.storage) {
        this.manager.storage.removeItem(makeAddonEnabledStorageKey(this.getHostId()));
        const legacyPrefix = this.manager.host?.addonLegacyPrefix || `${this.getHostId()}_`;
        this.manager.storage.removeItem(`${legacyPrefix}enabled_plugins`);
      }
      this.enabledIds.clear();
      this.hasExplicitSavedEnabled = false;
      this.enabledStateLoaded = true;
      for (const manifest of this.registry.values()) {
        if (this.matchesHost(manifest) && this.isDefaultEnabledForHost(manifest)) {
          this.enabledIds.add(manifest.id);
        }
      }
      return this.syncAll({ openWindows: true });
    }
    // ==================== 能力总线 ====================
    registerCapability(name, handler) {
      if (typeof name !== "string" || !name || typeof handler !== "function") {
        throw new TypeError("registerCapability \u9700\u8981\u6709\u6548\u7684\u80FD\u529B\u540D\u4E0E\u5904\u7406\u51FD\u6570");
      }
      this.capabilities.set(name, handler);
      return () => {
        if (this.capabilities.get(name) === handler) {
          this.capabilities.delete(name);
        }
      };
    }
    unregisterCapability(name, handler) {
      if (!handler || this.capabilities.get(name) === handler) {
        return this.capabilities.delete(name);
      }
      return false;
    }
    hasCapability(name) {
      return this.capabilities.has(name);
    }
    async invokeCapability(name, payload = {}) {
      const handler = this.capabilities.get(name);
      if (!handler) return { handled: false, reason: "no_handler" };
      try {
        const result = await handler(payload, { manager: this.manager, addons: this });
        if (result && typeof result === "object") {
          return { handled: result.handled !== false, ...result };
        }
        return { handled: result !== false, value: result };
      } catch (error) {
        this.manager.reportError(error, { phase: "invokeCapability", key: name });
        return { handled: false, error };
      }
    }
    // ==================== 跨软件全局共享存储 ====================
    getSharedData(addonId, fallback = null) {
      const parsed = readJson(this.manager.storage, makeGlobalAddonDataStorageKey(addonId));
      return parsed !== null ? parsed : fallback;
    }
    setSharedData(addonId, value) {
      const ok = writeJson(this.manager.storage, makeGlobalAddonDataStorageKey(addonId), value);
      if (ok) {
        this.manager.emitter.emit("addonDataChange", { addonId, value, external: false });
      }
      return ok;
    }
    // ==================== 统一加载项中心模态窗 ====================
    renderManagerBody(container) {
      const doc = this.manager.documentRef;
      container.replaceChildren();
      const intro = doc.createElement("div");
      intro.className = "cgowm-addon-intro";
      intro.textContent = "\u542F\u7528\u6216\u7BA1\u7406\u8DE8\u5E94\u7528\u529F\u80FD\u52A0\u8F7D\u9879\uFF0C\u5DF2\u542F\u7528\u7684\u52A0\u8F7D\u9879\u5C06\u4EE5\u7EDF\u4E00 CGoWM \u9762\u677F\u6216\u79FB\u52A8\u7AEF\u62BD\u5C49\u80F6\u56CA\u5448\u73B0\u3002";
      container.appendChild(intro);
      const visibleAddons = this.listAddons({ includeHidden: false });
      if (visibleAddons.length === 0) {
        const empty = doc.createElement("div");
        empty.className = "cgowm-addon-empty";
        empty.textContent = "\u5F53\u524D\u5DE5\u4F5C\u533A\u6682\u65E0\u53EF\u7528\u52A0\u8F7D\u9879";
        container.appendChild(empty);
        return;
      }
      const grouped = /* @__PURE__ */ new Map();
      for (const cat of CATEGORY_ORDER) grouped.set(cat, []);
      for (const addon of visibleAddons) {
        const cat = grouped.has(addon.category) ? addon.category : "other";
        grouped.get(cat).push(addon);
      }
      const listEl = doc.createElement("div");
      listEl.className = "cgowm-addon-categories";
      for (const cat of CATEGORY_ORDER) {
        const items = grouped.get(cat) || [];
        if (items.length === 0) continue;
        const section = doc.createElement("section");
        section.className = "cgowm-addon-category";
        const heading = doc.createElement("div");
        heading.className = "cgowm-addon-category-title";
        heading.textContent = items[0].categoryName || DEFAULT_CATEGORY_NAMES[cat] || "\u6269\u5C55\u5DE5\u5177";
        section.appendChild(heading);
        const grid = doc.createElement("div");
        grid.className = "cgowm-addon-list";
        for (const addon of items) {
          const card = doc.createElement("div");
          card.className = `cgowm-addon-card${addon.enabled ? " is-enabled" : ""}${addon.canUse ? "" : " is-disabled"}`;
          card.dataset.addonId = addon.id;
          const iconBox = doc.createElement("div");
          iconBox.className = "cgowm-addon-icon";
          appendSafeVisual(iconBox, addon.icon || "plugin", {
            iconElementFactory: this.manager.host.iconElementFactory || ((name, documentRef) => {
              const ownerDoc = documentRef || doc;
              const el = ownerDoc.createElement("cgo-icon");
              el.setAttribute("name", name);
              el.setAttribute("size", "18");
              return el;
            })
          });
          const meta = doc.createElement("div");
          meta.className = "cgowm-addon-meta";
          const titleRow = doc.createElement("div");
          titleRow.className = "cgowm-addon-title-row";
          const title = doc.createElement("span");
          title.className = "cgowm-addon-name";
          title.textContent = addon.name;
          titleRow.appendChild(title);
          if (addon.isCrossApp) {
            const badge = doc.createElement("span");
            badge.className = "cgowm-addon-badge";
            badge.textContent = "\u8DE8\u8F6F\u4EF6";
            titleRow.appendChild(badge);
          }
          if (!addon.canUse) {
            const permBadge = doc.createElement("span");
            permBadge.className = "cgowm-addon-badge is-locked";
            permBadge.textContent = "\u53EA\u8BFB";
            titleRow.appendChild(permBadge);
          }
          const desc = doc.createElement("div");
          desc.className = "cgowm-addon-desc";
          desc.textContent = addon.description || "\u6269\u5C55\u5DE5\u4F5C\u533A\u529F\u80FD\u9762\u677F";
          meta.append(titleRow, desc);
          const actions = doc.createElement("div");
          actions.className = "cgowm-addon-actions";
          if (addon.enabled && addon.canUse) {
            const focusBtn = doc.createElement("button");
            focusBtn.type = "button";
            focusBtn.className = "cgowm-addon-focus-btn";
            focusBtn.textContent = "\u5B9A\u4F4D";
            focusBtn.title = "\u663E\u793A\u5E76\u805A\u7126\u9762\u677F";
            focusBtn.addEventListener("click", () => {
              this.focusAddon(addon.id);
              this.activeDialog?.close?.();
            });
            actions.appendChild(focusBtn);
          }
          const toggleBtn = doc.createElement("button");
          toggleBtn.type = "button";
          toggleBtn.className = `cgowm-addon-toggle${addon.enabled ? " is-on" : ""}`;
          toggleBtn.setAttribute("role", "switch");
          toggleBtn.setAttribute("aria-checked", addon.enabled ? "true" : "false");
          toggleBtn.setAttribute("aria-label", `${addon.enabled ? "\u5173\u95ED" : "\u542F\u7528"} ${addon.name}`);
          toggleBtn.disabled = !addon.canUse;
          const thumb = doc.createElement("span");
          thumb.className = "cgowm-addon-toggle-thumb";
          toggleBtn.appendChild(thumb);
          toggleBtn.addEventListener("click", async () => {
            if (!addon.canUse) return;
            toggleBtn.disabled = true;
            try {
              await this.toggleAddon(addon.id, !addon.enabled, { interactive: true, focusMobile: !addon.enabled });
            } finally {
              this.refreshModalContent();
            }
          });
          actions.appendChild(toggleBtn);
          card.append(iconBox, meta, actions);
          grid.appendChild(card);
        }
        section.appendChild(grid);
        listEl.appendChild(section);
      }
      container.appendChild(listEl);
    }
    refreshModalContent() {
      if (!this.activeDialog || this.activeDialog.state.lifecycle === "destroyed") return;
      const hostEl = this.activeDialog.contentElement.querySelector(".cgowm-addon-manager-body");
      if (hostEl) {
        this.renderManagerBody(hostEl);
      }
    }
    openAddonManager(options = {}) {
      if (!this.manager.initialized) {
        throw new Error("\u8BF7\u5148\u8C03\u7528 CGoWM.init()");
      }
      this.loadEnabledState();
      if (this.activeDialog && this.activeDialog.state.lifecycle !== "destroyed") {
        this.refreshModalContent();
        this.activeDialog.open();
        this.activeDialog.bringToFront();
        return this.activeDialog;
      }
      const doc = this.manager.documentRef;
      const body = doc.createElement("div");
      body.className = "cgowm-addon-manager-body";
      this.renderManagerBody(body);
      const dialog = this.manager.dialogApi.dialog({
        panelId: options.panelId || "cgowm-addon-manager",
        title: options.title || "\u52A0\u8F7D\u9879\u4E2D\u5FC3",
        icon: options.icon || "puzzle",
        className: ["cgowm-addon-manager-window", options.className || ""].filter(Boolean).join(" "),
        width: options.width || 560,
        height: options.height || "auto",
        modal: options.modal !== false,
        destroyOnClose: true,
        closeOnEscape: true,
        closeOnOverlay: true,
        zGroup: options.zGroup || "dialog",
        content: body,
        onClose: () => {
          if (this.activeDialog === dialog) {
            this.activeDialog = null;
          }
          options.onClose?.();
        }
      });
      this.activeDialog = dialog;
      return dialog;
    }
    dispose() {
      const win = this.manager.windowRef;
      if (this.listenersBound && win?.removeEventListener) {
        win.removeEventListener("vitool:permissions-updated", this.boundPermUpdate);
        win.removeEventListener("storage", this.boundStorage);
      }
      this.listenersBound = false;
      this.capabilities.clear();
      this.windowKeys.clear();
      this.activeDialog = null;
    }
  };

  // vendor/cgo-wm.c1a2b556/emitter.js
  var EventEmitter = class {
    constructor(onError = null) {
      this.listeners = /* @__PURE__ */ new Map();
      this.onError = onError;
    }
    on(event, handler) {
      if (typeof handler !== "function") throw new TypeError("\u4E8B\u4EF6\u5904\u7406\u5668\u5FC5\u987B\u662F\u51FD\u6570");
      if (!this.listeners.has(event)) this.listeners.set(event, /* @__PURE__ */ new Set());
      this.listeners.get(event).add(handler);
      return () => this.off(event, handler);
    }
    off(event, handler) {
      const handlers = this.listeners.get(event);
      if (!handlers) return;
      handlers.delete(handler);
      if (!handlers.size) this.listeners.delete(event);
    }
    emit(event, detail) {
      const handlers = [...this.listeners.get(event) || [], ...this.listeners.get("*") || []];
      for (const handler of handlers) {
        try {
          handler(detail, event);
        } catch (error) {
          this.onError?.(error, { event, detail });
        }
      }
    }
    clear() {
      this.listeners.clear();
    }
  };

  // vendor/cgo-wm.c1a2b556/dialogs.js
  function createDialogContent(manager, kind, message, options, settle) {
    const doc = manager.documentRef;
    const wrapper = doc.createElement("form");
    wrapper.className = `cgowm-dialog cgowm-dialog-${kind}`;
    wrapper.addEventListener("submit", (event) => event.preventDefault());
    const body = doc.createElement("div");
    body.className = "cgowm-dialog-message";
    body.textContent = String(message ?? "");
    wrapper.appendChild(body);
    let input = null;
    if (kind === "prompt") {
      input = doc.createElement(options.multiline ? "textarea" : "input");
      input.className = "cgowm-dialog-input";
      input.value = options.defaultValue ?? "";
      input.placeholder = options.placeholder || "";
      input.setAttribute("aria-label", options.inputLabel || String(message || "\u8BF7\u8F93\u5165\u5185\u5BB9"));
      wrapper.appendChild(input);
    }
    const actions = doc.createElement("div");
    actions.className = "cgowm-dialog-actions";
    if (kind !== "alert") {
      const cancel = doc.createElement("button");
      cancel.type = "button";
      cancel.className = "cgowm-dialog-button cgowm-dialog-cancel";
      cancel.textContent = options.cancelText || "\u53D6\u6D88";
      cancel.addEventListener("click", () => settle(kind === "prompt" ? null : false));
      actions.appendChild(cancel);
    }
    const confirm = doc.createElement("button");
    confirm.type = "submit";
    confirm.className = `cgowm-dialog-button cgowm-dialog-confirm${options.danger ? " is-danger" : ""}`;
    confirm.textContent = options.confirmText || "\u786E\u5B9A";
    confirm.addEventListener("click", () => settle(kind === "prompt" ? input.value : true));
    actions.appendChild(confirm);
    wrapper.appendChild(actions);
    wrapper.addEventListener("keydown", (event) => {
      if (event.key === "Enter" && (!options.multiline || event.metaKey || event.ctrlKey)) {
        event.preventDefault();
        settle(kind === "prompt" ? input.value : true);
      }
    });
    return { wrapper, input, confirm };
  }
  function createDialogApi(manager) {
    let sequence = 0;
    const showSimple = (kind, message, options = {}) => new Promise((resolve) => {
      const panelId = `dialog-${kind}-${Date.now()}-${++sequence}`;
      let instance = null;
      let settled = false;
      const settle = (value) => {
        if (settled) return;
        settled = true;
        instance?.destroy();
        resolve(value);
      };
      const { wrapper, input, confirm } = createDialogContent(manager, kind, message, options, settle);
      instance = manager.register({
        programId: manager.host.programId,
        panelId,
        title: options.title || (kind === "confirm" ? "\u8BF7\u786E\u8BA4" : kind === "prompt" ? "\u8BF7\u8F93\u5165" : "\u63D0\u793A"),
        icon: options.icon !== void 0 ? options.icon : kind === "confirm" ? "help" : kind === "prompt" ? "edit" : "info",
        content: wrapper,
        mode: "float",
        allowModes: ["float"],
        desktopPresentation: "modal",
        mobileMode: "modal",
        showMinimize: false,
        showMaximize: false,
        showClose: options.showClose !== false,
        closeOnEscape: true,
        closeOnOverlay: options.closeOnOverlay !== false,
        rememberPosition: false,
        resizable: options.resizable !== false,
        groupable: false,
        defaultWidth: options.width || 400,
        defaultHeight: options.height ?? "auto",
        minWidth: options.minWidth || 260,
        minHeight: options.minHeight || 120,
        zGroup: "dialog",
        role: "alertdialog"
      });
      const originalClose = instance.close.bind(instance);
      instance.close = () => {
        const result = originalClose();
        settle(kind === "prompt" ? null : kind === "confirm" ? false : true);
        return result;
      };
      instance.open();
      manager.windowRef.requestAnimationFrame(() => (input || confirm).focus({ preventScroll: true }));
    });
    const showDialog = (options = {}) => {
      const panelId = options.panelId || `dialog-custom-${Date.now()}-${++sequence}`;
      const key = `${manager.host.programId}:${panelId}`;
      const isModal = options.modal !== false;
      const destroyOnClose = options.destroyOnClose !== false;
      const existing = manager.get(key);
      if (existing && existing.state.lifecycle !== "destroyed") {
        if (options.title) existing.update({ title: options.title });
        existing.__cgowmDialogOnClose = typeof options.onClose === "function" ? options.onClose : existing.__cgowmDialogOnClose;
        existing.__cgowmDialogClosedNotified = false;
        existing.open();
        existing.bringToFront();
        return existing;
      }
      const viewportW = manager.windowRef.innerWidth || 1024;
      const viewportH = manager.windowRef.innerHeight || 768;
      const width = options.width || 420;
      const height = options.height ?? "auto";
      const estH = Number.isFinite(Number(height)) ? Number(height) : 320;
      const defaultPosition = options.defaultPosition || (isModal ? null : {
        x: Math.max(16, Math.round((viewportW - width) / 2)),
        y: Math.max(56, Math.round((viewportH - estH) / 2))
      });
      const instance = manager.register({
        programId: manager.host.programId,
        panelId,
        elementId: options.elementId || void 0,
        title: options.title || "\u5BF9\u8BDD\u6846",
        shortTitle: options.shortTitle || options.title || "",
        icon: options.icon !== void 0 ? options.icon : "window",
        className: ["cgowm-custom-dialog", options.className || ""].filter(Boolean).join(" "),
        content: options.content,
        mode: "float",
        allowModes: ["float"],
        desktopPresentation: isModal ? "modal" : null,
        mobileMode: isModal ? "modal" : options.mobileMode || "sheet",
        showMinimize: isModal ? false : options.showMinimize === true,
        showMaximize: false,
        minimizeMode: "collapse",
        showClose: options.showClose !== false,
        closeOnEscape: options.closeOnEscape !== false,
        closeOnOverlay: isModal ? options.closeOnOverlay !== false : false,
        rememberPosition: options.rememberPosition === true,
        resizable: options.resizable !== false,
        groupable: false,
        defaultWidth: width,
        defaultHeight: height,
        minWidth: options.minWidth || 260,
        minHeight: options.minHeight || 120,
        defaultPosition,
        zGroup: options.zGroup || (isModal ? "dialog" : "overlay"),
        role: isModal ? "dialog" : "region",
        restoreStateOnRegister: false
      });
      instance.__cgowmDialogOnClose = typeof options.onClose === "function" ? options.onClose : null;
      instance.__cgowmDialogClosing = false;
      instance.__cgowmDialogClosedNotified = false;
      const notifyClose = () => {
        if (instance.__cgowmDialogClosedNotified) return;
        instance.__cgowmDialogClosedNotified = true;
        try {
          instance.__cgowmDialogOnClose?.(instance);
        } catch (error) {
          manager.reportError(error, { phase: "dialogOnClose", key: instance.key });
        }
      };
      const rawOpen = instance.open.bind(instance);
      instance.open = (...args) => {
        instance.__cgowmDialogClosedNotified = false;
        return rawOpen(...args);
      };
      const rawClose = instance.close.bind(instance);
      const rawDestroy = instance.destroy.bind(instance);
      instance.close = () => {
        if (instance.__cgowmDialogClosing) return false;
        instance.__cgowmDialogClosing = true;
        try {
          const result = rawClose();
          notifyClose();
          if (destroyOnClose && instance.state.lifecycle !== "destroyed") {
            rawDestroy();
          }
          return result;
        } finally {
          instance.__cgowmDialogClosing = false;
        }
      };
      instance.destroy = () => {
        if (instance.__cgowmDialogClosing) return false;
        instance.__cgowmDialogClosing = true;
        try {
          notifyClose();
          return rawDestroy();
        } finally {
          instance.__cgowmDialogClosing = false;
        }
      };
      instance.open();
      return instance;
    };
    return {
      alert: (message, options) => showSimple("alert", message, options),
      confirm: (message, options) => showSimple("confirm", message, options),
      prompt: (message, options) => showSimple("prompt", message, options),
      dialog: (options) => showDialog(options)
    };
  }

  // vendor/cgo-wm.c1a2b556/sheet-controller.js
  var STAGE_ORDER = ["collapsed", "half", "full"];
  function calculateSheetDetents({ viewportHeight, safeTop = 0, headerHeight = 64, footerHeight = 0, detents }) {
    const full = Math.max(0, safeTop);
    const half = Math.max(full + 160, Math.round(viewportHeight * 0.46));
    const collapsed = Math.max(half + 72, viewportHeight - Math.max(48, headerHeight) - footerHeight);
    const all = { full, half: Math.min(half, viewportHeight - 96), collapsed: Math.min(collapsed, viewportHeight - 40) };
    return Object.fromEntries((detents || STAGE_ORDER).map((stage) => [stage, all[stage]]));
  }
  function chooseSheetDetent({ current, startTop, endTop, velocity = 0, detents }) {
    const available = STAGE_ORDER.filter((stage) => Number.isFinite(detents[stage]));
    if (!available.length) return null;
    const currentIndex = Math.max(0, available.indexOf(current));
    const delta = endTop - startTop;
    const fast = Math.abs(velocity) >= 1.8;
    if (fast) return velocity < 0 ? available[available.length - 1] : available[0];
    if (Math.abs(delta) < 8) return current;
    return available[clamp(currentIndex + (delta < 0 ? 1 : -1), 0, available.length - 1)];
  }
  var SheetController = class {
    constructor(instance) {
      this.instance = instance;
      this.element = instance.element;
      this.dragging = false;
      this.raf = null;
      this.onViewportResize = this.onViewportResize.bind(this);
      this.onPointerDown = this.onPointerDown.bind(this);
      this.onPointerMove = this.onPointerMove.bind(this);
      this.onPointerUp = this.onPointerUp.bind(this);
    }
    connect() {
      this.grabber = this.element.querySelector(".cgowm-grabber");
      this.handle = this.element.querySelector(".cgowm-titlebar-drag-handle");
      this.grabber?.addEventListener("pointerdown", this.onPointerDown);
      this.handle?.addEventListener("pointerdown", this.onPointerDown);
      const viewport = this.instance.manager.windowRef.visualViewport;
      viewport?.addEventListener("resize", this.onViewportResize);
      this.recalculate();
      this.apply(this.instance.state.mobileDetent, false);
    }
    disconnect() {
      this.grabber?.removeEventListener("pointerdown", this.onPointerDown);
      this.handle?.removeEventListener("pointerdown", this.onPointerDown);
      this.removePointerListeners();
      this.instance.manager.windowRef.visualViewport?.removeEventListener("resize", this.onViewportResize);
      if (this.raf) this.instance.manager.windowRef.cancelAnimationFrame(this.raf);
    }
    onViewportResize() {
      if (this.dragging) return;
      this.recalculate();
      const targetDetent = this.element.dataset.ducking === "true" ? "collapsed" : this.instance.state.mobileDetent;
      this.apply(targetDetent, false);
    }
    recalculate() {
      const win = this.instance.manager.windowRef;
      const viewportHeight = win.visualViewport?.height || win.innerHeight;
      const workArea = typeof this.instance.manager.getWorkArea === "function" ? this.instance.manager.getWorkArea() : null;
      let headerHeight = Number(this.instance.config.mobileCollapsedHeaderHeight || 0);
      if (!headerHeight) {
        const titlebar = this.element.querySelector(".cgowm-titlebar");
        const elRect = this.element.getBoundingClientRect?.();
        const tbRect = titlebar?.getBoundingClientRect?.();
        if (tbRect && tbRect.height > 0 && elRect && tbRect.bottom > elRect.top) {
          headerHeight = Math.max(48, Math.round(tbRect.bottom - elRect.top));
        } else {
          const grabberH = this.grabber?.getBoundingClientRect?.().height || 17;
          headerHeight = Math.max(48, Math.round(grabberH + (tbRect?.height || 47)));
        }
      }
      const explicitSafeTop = this.instance.manager.host?.mobileSafeTop;
      const safeTop = Number.isFinite(Number(explicitSafeTop)) ? Number(explicitSafeTop) : Number(workArea?.top || 0);
      const explicitFooter = this.instance.config.mobileFooterHeight;
      const footerHeight = Number.isFinite(Number(explicitFooter)) ? Number(explicitFooter) : workArea ? Math.max(0, Math.round((workArea.viewportHeight || viewportHeight) - workArea.bottom)) : 0;
      this.detents = calculateSheetDetents({
        viewportHeight,
        safeTop,
        headerHeight,
        footerHeight,
        detents: this.instance.config.mobileDetents
      });
      this.element.style.setProperty("--cgowm-sheet-full-top", `${this.detents.full ?? 0}px`);
      this.element.style.setProperty("--cgowm-sheet-bottom", `${footerHeight}px`);
      this.element.style.setProperty("--cgowm-sheet-safe-bottom", footerHeight > 0 ? "0px" : "var(--cwm-safe-bottom)");
    }
    onPointerDown(event) {
      if (this.dragging || !this.instance.config.mobileResizable || event.button !== 0) return;
      if (event.target?.closest?.("button, a, input, select, textarea, .cgowm-mobile-pill, .cgowm-mobile-action-btn")) return;
      event.preventDefault();
      this.dragging = true;
      this.startY = event.clientY;
      this.lastY = event.clientY;
      this.lastAt = event.timeStamp;
      this.velocity = 0;
      this.startTop = this.detents[this.instance.state.mobileDetent] ?? this.detents.half ?? 0;
      this.element.dataset.sheetDragging = "true";
      event.currentTarget?.setPointerCapture?.(event.pointerId);
      this.pointerId = event.pointerId;
      this.instance.manager.documentRef.addEventListener("pointermove", this.onPointerMove, { passive: false });
      this.instance.manager.documentRef.addEventListener("pointerup", this.onPointerUp);
      this.instance.manager.documentRef.addEventListener("pointercancel", this.onPointerUp);
    }
    onPointerMove(event) {
      if (!this.dragging) return;
      event.preventDefault();
      const now = event.timeStamp;
      const elapsed = Math.max(1, now - this.lastAt);
      this.velocity = (event.clientY - this.lastY) / elapsed;
      this.lastY = event.clientY;
      this.lastAt = now;
      const values = Object.values(this.detents);
      const top = clamp(this.startTop + event.clientY - this.startY, Math.min(...values), Math.max(...values));
      this.setTop(top);
      this.instance.manager.emitter.emit("detentChange", {
        key: this.instance.key,
        detent: this.instance.state.mobileDetent,
        dragging: true,
        top
      });
    }
    onPointerUp(event) {
      if (!this.dragging) return;
      this.dragging = false;
      delete this.element.dataset.sheetDragging;
      const next = chooseSheetDetent({
        current: this.instance.state.mobileDetent,
        startTop: this.startY,
        endTop: event.clientY ?? this.lastY,
        velocity: this.velocity,
        detents: this.detents
      });
      this.removePointerListeners();
      if (next) this.instance.setMobileDetent(next);
    }
    removePointerListeners() {
      const doc = this.instance.manager.documentRef;
      doc.removeEventListener("pointermove", this.onPointerMove);
      doc.removeEventListener("pointerup", this.onPointerUp);
      doc.removeEventListener("pointercancel", this.onPointerUp);
    }
    setTop(top) {
      const full = this.detents.full ?? 0;
      this.element.style.setProperty("--cgowm-sheet-offset", `${top - full}px`);
    }
    apply(detent, animate = true) {
      if (!this.detents?.[detent] && this.detents?.[detent] !== 0) return false;
      const targetTop = this.detents[detent];
      const win = this.instance.manager.windowRef;
      if (!animate || win.matchMedia?.("(prefers-reduced-motion: reduce)").matches) {
        this.setTop(targetTop);
        return true;
      }
      const full = this.detents.full ?? 0;
      const computed = win.getComputedStyle(this.element);
      const startOffset = Number.parseFloat(computed.getPropertyValue("--cgowm-sheet-offset")) || 0;
      const targetOffset = targetTop - full;
      const duration = Math.min(360, Math.max(180, Math.abs(targetOffset - startOffset) * 0.75));
      const startedAt = win.performance.now();
      this.element.dataset.sheetSettling = "true";
      const tick = (now) => {
        const progress = Math.min(1, (now - startedAt) / duration);
        const eased = 1 - Math.pow(1 - progress, 3);
        this.element.style.setProperty("--cgowm-sheet-offset", `${startOffset + (targetOffset - startOffset) * eased}px`);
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
  };

  // vendor/cgo-wm.c1a2b556/storage.js
  var PANEL_KEY_PATTERN = /^[a-zA-Z0-9][a-zA-Z0-9:._-]{0,255}$/;
  function makeStorageKey(hostId, key) {
    return `cgowm:v${STORAGE_SCHEMA_VERSION}:${hostId}:${key}:state`;
  }
  function makeWorkspaceStorageKey(hostId, programId = hostId) {
    return `cgowm:v${STORAGE_SCHEMA_VERSION}:${hostId}:${programId}:workspace:state`;
  }
  function makeMobileWorkspaceStorageKey(hostId, programId = hostId) {
    return `cgowm:v${STORAGE_SCHEMA_VERSION}:${hostId}:${programId}:mobile:state`;
  }
  function sanitizeMobileWorkspaceState(value, defaults = {}) {
    const defaultDetent = MOBILE_DETENTS.includes(defaults.detent) ? defaults.detent : "half";
    const rawKey = typeof value?.activeKey === "string" && PANEL_KEY_PATTERN.test(value.activeKey) ? value.activeKey : null;
    const fallbackKey = typeof defaults.activeKey === "string" && PANEL_KEY_PATTERN.test(defaults.activeKey) ? defaults.activeKey : null;
    const detent = MOBILE_DETENTS.includes(value?.detent) ? value.detent : defaultDetent;
    return {
      schema: STORAGE_SCHEMA_VERSION,
      activeKey: rawKey || fallbackKey,
      detent
    };
  }
  function readMobileWorkspaceState(storage, storageKey, defaults = {}) {
    if (!storage) return sanitizeMobileWorkspaceState(null, defaults);
    try {
      const raw = storage.getItem(storageKey);
      if (!raw) return sanitizeMobileWorkspaceState(null, defaults);
      const parsed = JSON.parse(raw);
      if (parsed?.schema !== STORAGE_SCHEMA_VERSION) return sanitizeMobileWorkspaceState(null, defaults);
      return sanitizeMobileWorkspaceState(parsed, defaults);
    } catch {
      return sanitizeMobileWorkspaceState(null, defaults);
    }
  }
  function writeMobileWorkspaceState(storage, storageKey, state) {
    if (!storage) return false;
    try {
      const clean = sanitizeMobileWorkspaceState(state);
      storage.setItem(storageKey, JSON.stringify(clean));
      return true;
    } catch {
      return false;
    }
  }
  function sanitizePersistedState(value, config, viewport = {}) {
    if (!value || value.schema !== STORAGE_SCHEMA_VERSION) return null;
    const width = clamp(value.width ?? config.defaultWidth, config.minWidth, Math.max(config.minWidth, viewport.width || 4e3));
    const rawHeight = value.height ?? config.defaultHeight;
    const height = rawHeight === "auto" || !Number.isFinite(Number(rawHeight)) ? "auto" : clamp(rawHeight, config.minHeight, Math.max(config.minHeight, viewport.height || 4e3));
    const dockHeight = value.dockHeight === "auto" || value.dockHeight === void 0 || value.dockHeight === null ? config.dockHeight ?? "auto" : clamp(value.dockHeight, config.minHeight, Math.max(config.minHeight, viewport.height || 4e3));
    const maxX = Math.max(0, (viewport.width || 4e3) - Math.min(width, viewport.width || width));
    const numericHeight = height === "auto" ? config.minHeight : height;
    const maxY = Math.max(0, (viewport.height || 4e3) - Math.min(numericHeight, viewport.height || numericHeight));
    return {
      schema: STORAGE_SCHEMA_VERSION,
      lifecycle: ["visible", "minimized", "hidden"].includes(value.lifecycle) ? value.lifecycle : "hidden",
      mode: config.allowModes.includes(value.mode) ? value.mode : config.mode,
      sidebarSide: value.sidebarSide === "right" ? "right" : "left",
      mobileDetent: config.mobileDetents.includes(value.mobileDetent) ? value.mobileDetent : config.mobileDefaultDetent,
      x: clamp(value.x ?? 0, 0, maxX),
      y: clamp(value.y ?? 0, 0, maxY),
      width,
      height,
      dockHeight,
      maximized: Boolean(value.maximized)
    };
  }
  function readWindowState(storage, storageKey, config, viewport) {
    if (!storage || !config.rememberPosition) return null;
    try {
      const raw = storage.getItem(storageKey);
      return raw ? sanitizePersistedState(JSON.parse(raw), config, viewport) : null;
    } catch {
      return null;
    }
  }
  function hasWindowState(storage, storageKey) {
    if (!storage) return false;
    try {
      const raw = storage.getItem(storageKey);
      if (!raw) return false;
      const parsed = JSON.parse(raw);
      return Boolean(parsed && parsed.schema === STORAGE_SCHEMA_VERSION);
    } catch {
      return false;
    }
  }
  function writeWindowState(storage, storageKey, state, config) {
    if (!storage || !config.rememberPosition) return false;
    try {
      storage.setItem(storageKey, JSON.stringify({
        schema: STORAGE_SCHEMA_VERSION,
        lifecycle: state.lifecycle,
        mode: state.mode,
        sidebarSide: state.sidebarSide,
        mobileDetent: state.mobileDetent,
        x: state.x,
        y: state.y,
        width: state.width,
        height: state.height,
        dockHeight: state.dockHeight ?? "auto",
        maximized: Boolean(state.maximized)
      }));
      return true;
    } catch {
      return false;
    }
  }
  function uniquePanelKeys(list) {
    if (!Array.isArray(list)) return [];
    return [...new Set(list.filter((item) => typeof item === "string" && PANEL_KEY_PATTERN.test(item)))];
  }
  function sanitizeGroups(groups) {
    if (!Array.isArray(groups)) return [];
    const usedKeys = /* @__PURE__ */ new Set();
    const result = [];
    for (const group of groups) {
      if (!group || typeof group !== "object") continue;
      const keys = uniquePanelKeys(group.keys).filter((key) => !usedKeys.has(key));
      if (keys.length < 2) continue;
      keys.forEach((key) => usedKeys.add(key));
      const activeKey = keys.includes(group.activeKey) ? group.activeKey : keys[0];
      const id = typeof group.id === "string" && PANEL_KEY_PATTERN.test(group.id) ? group.id : `group-${result.length + 1}`;
      result.push({ id, keys, activeKey });
    }
    return result;
  }
  function sanitizeStacks(stacks) {
    if (!Array.isArray(stacks)) return [];
    const usedKeys = /* @__PURE__ */ new Set();
    const result = [];
    for (const stack of stacks) {
      if (!stack || typeof stack !== "object") continue;
      const keys = uniquePanelKeys(stack.keys).filter((key) => !usedKeys.has(key));
      if (keys.length < 2) continue;
      keys.forEach((key) => usedKeys.add(key));
      const id = typeof stack.id === "string" && PANEL_KEY_PATTERN.test(stack.id) ? stack.id : `stack-${result.length + 1}`;
      result.push({ id, keys });
    }
    return result;
  }
  function sanitizeWorkspaceState(value, defaults = {}) {
    const defaultWidths = defaults.widths || {};
    const minW = Number.isFinite(defaults.minSidebarWidth) ? defaults.minSidebarWidth : 120;
    const maxW = Number.isFinite(defaults.maxSidebarWidth) ? defaults.maxSidebarWidth : 960;
    const baseLeftW = Number.isFinite(defaultWidths.left) ? defaultWidths.left : DEFAULT_SIDEBAR_WIDTH;
    const baseRightW = Number.isFinite(defaultWidths.right) ? defaultWidths.right : DEFAULT_SIDEBAR_WIDTH;
    const rawLeftOrder = value?.order?.left ?? defaults.order?.left ?? [];
    const rawRightOrder = value?.order?.right ?? defaults.order?.right ?? [];
    const leftOrder = uniquePanelKeys(rawLeftOrder);
    const rightOrder = uniquePanelKeys(rawRightOrder).filter((key) => !leftOrder.includes(key));
    const dockHeights = {};
    for (const [key, height] of Object.entries(value?.dockHeights || {})) {
      if (PANEL_KEY_PATTERN.test(key) && Number.isFinite(Number(height)) && Number(height) >= 48) {
        dockHeights[key] = clamp(Number(height), 48, 4e3);
      }
    }
    return {
      schema: STORAGE_SCHEMA_VERSION,
      initialized: Boolean(value?.initialized),
      activeSidebarSide: value?.activeSidebarSide === "right" ? "right" : "left",
      railCollapsed: Boolean(value?.railCollapsed),
      widths: {
        left: clamp(value?.widths?.left ?? baseLeftW, minW, maxW),
        right: clamp(value?.widths?.right ?? baseRightW, minW, maxW)
      },
      order: {
        left: leftOrder,
        right: rightOrder
      },
      dockHeights,
      groups: sanitizeGroups(value?.groups),
      stacks: sanitizeStacks(value?.stacks)
    };
  }
  function readWorkspaceState(storage, storageKey, defaults = {}) {
    if (!storage) return sanitizeWorkspaceState(null, defaults);
    try {
      const raw = storage.getItem(storageKey);
      if (!raw) return sanitizeWorkspaceState(null, defaults);
      const parsed = JSON.parse(raw);
      if (parsed?.schema !== STORAGE_SCHEMA_VERSION) return sanitizeWorkspaceState(null, defaults);
      return sanitizeWorkspaceState(parsed, defaults);
    } catch {
      return sanitizeWorkspaceState(null, defaults);
    }
  }
  function writeWorkspaceState(storage, storageKey, state) {
    if (!storage) return false;
    try {
      storage.setItem(storageKey, JSON.stringify({
        schema: STORAGE_SCHEMA_VERSION,
        initialized: Boolean(state.initialized),
        activeSidebarSide: state.activeSidebarSide === "right" ? "right" : "left",
        railCollapsed: Boolean(state.railCollapsed),
        widths: {
          left: Math.round(Number(state.widths?.left) || DEFAULT_SIDEBAR_WIDTH),
          right: Math.round(Number(state.widths?.right) || DEFAULT_SIDEBAR_WIDTH)
        },
        order: {
          left: uniquePanelKeys(state.order?.left),
          right: uniquePanelKeys(state.order?.right)
        },
        dockHeights: state.dockHeights || {},
        groups: sanitizeGroups(state.groups),
        stacks: sanitizeStacks(state.stacks)
      }));
      return true;
    } catch {
      return false;
    }
  }
  function clearHostStorage(storage, hostId) {
    if (!storage || typeof storage.length !== "number" || typeof storage.key !== "function") return 0;
    const prefix = `cgowm:v${STORAGE_SCHEMA_VERSION}:${hostId}:`;
    const keys = [];
    for (let i = 0; i < storage.length; i += 1) {
      const key = storage.key(i);
      if (key && key.startsWith(prefix)) keys.push(key);
    }
    keys.forEach((key) => storage.removeItem(key));
    return keys.length;
  }

  // vendor/cgo-wm.c1a2b556/workspace.js
  function snapFloatingRect(rect, otherRects = [], workArea = {}, threshold = DEFAULT_SNAP_THRESHOLD) {
    const width = Math.max(0, Number(rect.width) || 0);
    const height = Math.max(0, Number(rect.height) || 0);
    const minX = 0;
    const maxX = Math.max(0, (workArea.viewportWidth || 4e3) - width);
    const minY = Number.isFinite(workArea.top) ? workArea.top : 0;
    const maxY = Math.max(minY, (Number.isFinite(workArea.bottom) ? workArea.bottom : workArea.viewportHeight || 4e3) - Math.min(height || 32, 32));
    let nextX = Number(rect.x) || 0;
    let nextY = Number(rect.y) || 0;
    let bestDx = threshold + 1;
    let bestDy = threshold + 1;
    let snappedX = false;
    let snappedY = false;
    const trySnapX = (candidateX) => {
      const delta = Math.abs(candidateX - nextX);
      if (delta <= threshold && delta < bestDx) {
        bestDx = delta;
        nextX = candidateX;
        snappedX = true;
      }
    };
    const trySnapY = (candidateY) => {
      const delta = Math.abs(candidateY - nextY);
      if (delta <= threshold && delta < bestDy) {
        bestDy = delta;
        nextY = candidateY;
        snappedY = true;
      }
    };
    if (threshold > 0) {
      if (Number.isFinite(workArea.left)) trySnapX(workArea.left);
      if (Number.isFinite(workArea.right)) trySnapX(workArea.right - width);
      trySnapX(0);
      if (Number.isFinite(workArea.viewportWidth)) trySnapX(workArea.viewportWidth - width);
      trySnapY(minY);
      if (Number.isFinite(workArea.bottom)) trySnapY(workArea.bottom - height);
      for (const other of otherRects) {
        if (!other) continue;
        trySnapX(other.left);
        trySnapX(other.right);
        trySnapX(other.left - width);
        trySnapX(other.right - width);
        trySnapY(other.top);
        trySnapY(other.bottom);
        trySnapY(other.top - height);
        trySnapY(other.bottom - height);
      }
    }
    nextX = clamp(nextX, minX, maxX);
    nextY = clamp(nextY, minY, maxY);
    return {
      x: Math.round(nextX),
      y: Math.round(nextY),
      snappedX,
      snappedY,
      snapped: snappedX || snappedY
    };
  }
  function mergeWindowIntoGroup(groups = [], targetKey, incomingKey, makeId = () => `group-${Date.now()}`) {
    if (!targetKey || !incomingKey || targetKey === incomingKey) return groups;
    const cleaned = removeWindowFromGroups(groups, incomingKey);
    const existingIndex = cleaned.findIndex((group) => group.keys.includes(targetKey));
    if (existingIndex !== -1) {
      return cleaned.map((group, index) => {
        if (index !== existingIndex) return group;
        const keys = group.keys.includes(incomingKey) ? group.keys : [...group.keys, incomingKey];
        return { ...group, keys, activeKey: incomingKey };
      });
    }
    return [
      ...cleaned,
      {
        id: makeId(),
        keys: [targetKey, incomingKey],
        activeKey: incomingKey
      }
    ];
  }
  function removeWindowFromGroups(groups = [], key) {
    const next = [];
    for (const group of groups) {
      if (!group?.keys?.includes(key)) {
        if (group?.keys?.length >= 2) next.push({ ...group, keys: [...group.keys] });
        continue;
      }
      const keys = group.keys.filter((item) => item !== key);
      if (keys.length >= 2) {
        const activeKey = group.activeKey === key ? keys[0] : group.activeKey;
        next.push({ ...group, keys, activeKey: keys.includes(activeKey) ? activeKey : keys[0] });
      }
    }
    return next;
  }
  function attachWindowToStack(stacks = [], topKey, bottomKey, makeId = () => `stack-${Date.now()}`) {
    if (!topKey || !bottomKey || topKey === bottomKey) return stacks;
    const cleaned = detachWindowFromStacks(stacks, bottomKey);
    const index = cleaned.findIndex((stack) => stack.keys.includes(topKey));
    if (index !== -1) {
      return cleaned.map((stack, i) => {
        if (i !== index) return stack;
        const keys = [...stack.keys];
        const targetIdx = keys.indexOf(topKey);
        keys.splice(targetIdx + 1, 0, bottomKey);
        return { ...stack, keys };
      });
    }
    return [
      ...cleaned,
      {
        id: makeId(),
        keys: [topKey, bottomKey]
      }
    ];
  }
  function detachWindowFromStacks(stacks = [], key) {
    const next = [];
    for (const stack of stacks) {
      if (!stack?.keys?.includes(key)) {
        if (stack?.keys?.length >= 2) next.push({ ...stack, keys: [...stack.keys] });
        continue;
      }
      const keys = stack.keys.filter((item) => item !== key);
      if (keys.length >= 2) next.push({ ...stack, keys });
    }
    return next;
  }
  function reorderKeyList(list = [], movingKey, targetIndex = -1) {
    const filtered = list.filter((key) => key !== movingKey);
    if (targetIndex < 0 || targetIndex >= filtered.length) {
      filtered.push(movingKey);
    } else {
      filtered.splice(targetIndex, 0, movingKey);
    }
    return filtered;
  }

  // vendor/cgo-wm.c1a2b556/manager.js
  var RESIZE_DIRECTIONS = ["n", "e", "s", "w", "ne", "se", "sw", "nw"];
  function renderCgoIcon(manager, target, iconValue, size = 14) {
    if (!target) return;
    target.replaceChildren();
    if (iconValue) {
      appendSafeVisual(target, iconValue, {
        iconElementFactory: manager.host?.iconElementFactory || ((name, documentRef) => {
          const doc = documentRef || manager.documentRef;
          const iconElement = doc.createElement("cgo-icon");
          iconElement.setAttribute("name", name);
          iconElement.setAttribute("size", String(size));
          return iconElement;
        })
      });
      if (typeof iconValue === "string" && !iconValue.trim().startsWith("<svg")) {
        target.dataset.iconName = iconValue;
      } else {
        delete target.dataset.iconName;
      }
      target.hidden = target.childNodes.length === 0;
    } else {
      delete target.dataset.iconName;
      target.hidden = true;
    }
  }
  function createButton(manager, className, label, iconName = "", size = 14) {
    const button = manager.documentRef.createElement("button");
    button.type = "button";
    button.className = `cgowm-control ${className}`;
    button.setAttribute("aria-label", label);
    button.title = label;
    if (iconName) {
      renderCgoIcon(manager, button, iconName, size);
      button.hidden = false;
    }
    return button;
  }
  function viewportOf(manager) {
    const win = manager.windowRef;
    const docEl = manager.documentRef?.documentElement;
    return {
      width: win.innerWidth || docEl?.clientWidth || 1024,
      height: win.innerHeight || docEl?.clientHeight || 768
    };
  }
  function resolveElement(documentRef, target) {
    if (!target) return null;
    if (typeof target === "string") return documentRef.querySelector(target);
    return target.nodeType === 1 ? target : null;
  }
  function moveElementBefore(parent, node, referenceNode = null) {
    if (!parent || !node) return false;
    const ref = referenceNode && referenceNode.parentNode === parent ? referenceNode : null;
    if (node === ref) return false;
    if (node.parentNode === parent && node.nextSibling === ref) return false;
    if (node.isConnected && parent.isConnected && typeof parent.moveBefore === "function") {
      try {
        parent.moveBefore(node, ref);
        return true;
      } catch {
      }
    }
    if (ref) parent.insertBefore(node, ref);
    else parent.appendChild(node);
    return true;
  }
  function reconcileSidebarWindows(container, orderedElements) {
    const currentWindows = [...container.children].filter((child) => child.classList?.contains("cgowm-window"));
    const n = orderedElements.length;
    if (currentWindows.length === n && orderedElements.every((el, idx) => currentWindows[idx] === el)) {
      return;
    }
    const currentIndexMap = /* @__PURE__ */ new Map();
    currentWindows.forEach((el, idx) => currentIndexMap.set(el, idx));
    const oldIndices = orderedElements.map((el) => currentIndexMap.get(el) ?? -1);
    const dp = new Array(n).fill(0);
    const prev = new Array(n).fill(-1);
    let bestLen = 0;
    let bestEnd = -1;
    for (let i = 0; i < n; i += 1) {
      if (oldIndices[i] < 0) continue;
      dp[i] = 1;
      for (let j = 0; j < i; j += 1) {
        if (oldIndices[j] >= 0 && oldIndices[j] < oldIndices[i] && dp[j] + 1 > dp[i]) {
          dp[i] = dp[j] + 1;
          prev[i] = j;
        }
      }
      if (dp[i] > bestLen) {
        bestLen = dp[i];
        bestEnd = i;
      }
    }
    const stationary = /* @__PURE__ */ new Set();
    for (let cur = bestEnd; cur !== -1; cur = prev[cur]) {
      stationary.add(orderedElements[cur]);
    }
    let anchor = null;
    for (let i = n - 1; i >= 0; i -= 1) {
      const el = orderedElements[i];
      if (!stationary.has(el)) {
        moveElementBefore(container, el, anchor);
      }
      anchor = el;
    }
  }
  function measureInset(documentRef, inset) {
    if (typeof inset === "number" && Number.isFinite(inset)) return Math.max(0, inset);
    if (typeof inset === "string" && inset.trim()) {
      const el = documentRef.querySelector(inset.trim());
      if (el) return Math.max(0, Math.round(el.getBoundingClientRect().height || el.offsetHeight || 0));
    }
    return 0;
  }
  function rectOf(el) {
    return el.getBoundingClientRect();
  }
  var CgoWindowInstance = class {
    constructor(manager, rawConfig) {
      this.manager = manager;
      this.config = normalizeConfig(rawConfig, manager.host);
      this.key = this.config.key;
      this.content = normalizeContent(this.config.content);
      this.contentCleanup = null;
      this.originalContentLocation = null;
      this.sheetController = null;
      this.dragSession = null;
      this.resizeSession = null;
      this.previousFocus = null;
      this.minimizedItem = null;
      this.modalOverlay = null;
      this.maximizeSnapshot = null;
      this.abortController = new AbortController();
      const viewport = viewportOf(manager);
      const saved = readWindowState(manager.storage, makeStorageKey(manager.host.hostId, this.key), this.config, viewport);
      this.savedLifecycle = saved?.lifecycle || null;
      const defaultPosition = this.config.defaultPosition || {
        x: Math.max(12, Math.round((viewport.width - this.config.defaultWidth) / 2)),
        y: Math.max(12, Math.round((viewport.height - Math.max(this.config.minHeight, 240)) / 2))
      };
      this.state = {
        lifecycle: saved?.lifecycle || "registered",
        mode: saved?.mode || this.config.mode,
        effectiveMode: this.config.mode,
        sidebarSide: saved?.sidebarSide || this.config.sidebarSide,
        mobileDetent: saved?.mobileDetent || this.config.mobileDefaultDetent,
        x: saved?.x ?? Number(defaultPosition.x ?? defaultPosition.left ?? 24),
        y: saved?.y ?? Number(defaultPosition.y ?? defaultPosition.top ?? 24),
        width: saved?.width ?? this.config.defaultWidth,
        height: saved?.height ?? this.config.defaultHeight,
        dockHeight: saved?.dockHeight ?? this.config.dockHeight ?? "auto",
        maximized: saved?.maximized || false
      };
      this.buildDom();
      this.mountContent();
      this.applyResponsiveMode();
      if (["visible", "minimized"].includes(this.state.lifecycle) && this.config.restoreStateOnRegister !== false) {
        this.open({ restoreLifecycle: true });
        if (this.state.lifecycle === "minimized") this.minimize({ persist: false });
      } else {
        this.state.lifecycle = saved?.lifecycle === "hidden" && this.config.restoreStateOnRegister !== false ? "hidden" : "registered";
        this.element.hidden = true;
      }
    }
    buildDom() {
      const doc = this.manager.documentRef;
      const element = doc.createElement("section");
      element.className = "cgowm-window";
      if (this.config.className) {
        const extraClasses = String(this.config.className).split(/\s+/).filter((name) => /^[a-zA-Z_][a-zA-Z0-9_-]*$/.test(name));
        element.classList.add(...extraClasses);
      }
      if (this.config.elementId) element.id = this.config.elementId;
      element.dataset.cgowmKey = this.key;
      element.dataset.program = this.config.programId;
      element.dataset.panel = this.config.panelId;
      if (this.config.unavailable) element.dataset.unavailable = "true";
      element.setAttribute("role", this.config.role || "region");
      element.setAttribute("aria-label", this.config.title || this.config.panelId);
      element.tabIndex = -1;
      const grabber = doc.createElement("div");
      grabber.className = "cgowm-grabber";
      grabber.setAttribute("aria-hidden", "true");
      grabber.hidden = !this.config.mobileGrabber;
      const titlebar = doc.createElement("header");
      titlebar.className = "cgowm-titlebar";
      titlebar.hidden = !this.config.showTitleBar;
      const dragHandle = doc.createElement("div");
      dragHandle.className = "cgowm-titlebar-drag-handle";
      const icon = doc.createElement("span");
      icon.className = "cgowm-icon";
      icon.setAttribute("aria-hidden", "true");
      this.renderIconVisual(icon, this.config.icon);
      const title = doc.createElement("span");
      title.className = "cgowm-title";
      if (this.config.titleSvg) {
        const visualTitle = doc.createElement("span");
        visualTitle.className = "cgowm-title-svg";
        if (appendSafeVisual(visualTitle, this.config.titleSvg)) title.replaceChildren(visualTitle);
        else title.textContent = this.config.title || this.config.panelId;
      } else {
        title.textContent = this.config.title || this.config.panelId;
      }
      const badge = doc.createElement("span");
      badge.className = "cgowm-title-badge";
      badge.textContent = this.config.badge || "";
      badge.hidden = !this.config.badge;
      dragHandle.append(icon, title, badge);
      const tabstrip = doc.createElement("div");
      tabstrip.className = "cgowm-tabstrip";
      tabstrip.setAttribute("role", "tablist");
      tabstrip.hidden = true;
      const controls = doc.createElement("div");
      controls.className = "cgowm-controls";
      const minimizeButton = createButton(this.manager, "cgowm-btn-minimize", "\u6700\u5C0F\u5316", "zoom-out", 13);
      const maximizeButton = createButton(this.manager, "cgowm-btn-maximize", "\u6700\u5927\u5316", "fullscn", 13);
      const closeButton = createButton(this.manager, "cgowm-btn-close", "\u5173\u95ED", "close", 13);
      minimizeButton.hidden = !this.config.showMinimize;
      maximizeButton.hidden = !this.config.showMaximize;
      closeButton.hidden = !this.config.showClose;
      controls.append(minimizeButton, maximizeButton, closeButton);
      titlebar.append(dragHandle, tabstrip, controls);
      const content = doc.createElement("div");
      content.className = "cgowm-content";
      content.dataset.cgowmContent = "";
      content.dataset.cgowmOwner = this.key;
      element.append(grabber, titlebar, content);
      for (const direction of RESIZE_DIRECTIONS) {
        const resizer = doc.createElement("div");
        resizer.className = `cgowm-resizer cgowm-resizer-${direction}`;
        resizer.dataset.direction = direction;
        resizer.setAttribute("aria-hidden", "true");
        resizer.hidden = !this.config.resizable;
        element.append(resizer);
      }
      this.element = element;
      this.titlebar = titlebar;
      this.dragHandle = dragHandle;
      this.tabstrip = tabstrip;
      this.iconElement = icon;
      this.contentElement = content;
      this.titleElement = title;
      this.badgeElement = badge;
      this.minimizeButton = minimizeButton;
      this.maximizeButton = maximizeButton;
      this.closeButton = closeButton;
      this.manager.root.appendChild(element);
      const signal = this.abortController.signal;
      dragHandle.addEventListener("pointerdown", (event) => this.startDrag(event, dragHandle), { signal });
      tabstrip.addEventListener("pointerdown", (event) => this.handleTabstripPointerDown(event), { signal });
      content.addEventListener("pointerdown", (event) => {
        const handle = event.target.closest?.("[data-cgowm-drag-handle]");
        if (!handle || !content.contains(handle)) return;
        if (event.target.closest('button, a, input, select, textarea, [role="button"], [contenteditable="true"]')) return;
        this.startDrag(event, handle);
      }, { signal });
      element.addEventListener("pointerdown", () => this.bringToFront(), { signal });
      minimizeButton.addEventListener("click", () => {
        if (this.state.lifecycle === "minimized") this.restore();
        else this.minimize();
      }, { signal });
      maximizeButton.addEventListener("click", () => this.toggleMaximize(), { signal });
      closeButton.addEventListener("click", () => this.close(), { signal });
      titlebar.addEventListener("dblclick", (event) => {
        if (event.target.closest(".cgowm-controls, .cgowm-tab")) return;
        if (this.config.showMaximize && this.state.effectiveMode === "window") {
          this.toggleMaximize();
        } else if (this.state.effectiveMode === "float" && this.config.showMinimize && this.resolveMinimizeMode() === "collapse") {
          if (this.state.lifecycle === "minimized") this.restore();
          else this.minimize();
        }
      }, { signal });
      element.querySelectorAll(".cgowm-resizer").forEach((resizer) => {
        const dir = resizer.dataset.direction;
        resizer.addEventListener("pointerdown", (event) => this.startResize(event, dir), { signal });
        if (dir === "s" || dir === "n") {
          resizer.addEventListener("dblclick", (event) => {
            const mode = this.state.effectiveMode;
            if (mode === "sidebar") {
              if (dir !== "s") return;
              event.stopPropagation();
              this.state.dockHeight = "auto";
              this.manager.setDockHeight(this.key, null);
              this.applyGeometry();
              this.persist();
              return;
            }
            if (["float", "window", "modal"].includes(mode) && this.content.kind !== "iframe") {
              event.stopPropagation();
              this.state.height = "auto";
              if (mode === "modal") {
                this.element.style.removeProperty("--cwm-modal-height");
              } else {
                this.applyGeometry();
                this.manager.reflowStacks();
              }
              this.persist();
              this.manager.emitter.emit("resize", {
                key: this.key,
                width: this.state.width,
                height: "auto",
                instance: this
              });
            }
          }, { signal });
        }
      });
    }
    renderIconVisual(target, iconValue, size = 15) {
      renderCgoIcon(this.manager, target, iconValue, size);
    }
    mountContent() {
      if (this.content.kind === "empty") return;
      if (this.content.kind === "element") {
        const element = this.content.element;
        this.originalContentLocation = { parent: element.parentNode, nextSibling: element.nextSibling };
        this.contentElement.appendChild(element);
        return;
      }
      if (this.content.kind === "factory") {
        const cleanup = this.content.mount(this.contentElement, this.publicContext());
        if (typeof cleanup === "function") this.contentCleanup = cleanup;
        return;
      }
      if (this.content.kind === "iframe") {
        const sourceUrl = new URL(this.content.src, this.manager.windowRef.location?.href || "http://localhost/");
        const allowedProtocols = /* @__PURE__ */ new Set(["http:", "https:", "about:"]);
        if (this.manager.windowRef.location?.protocol === "file:") allowedProtocols.add("file:");
        if (!allowedProtocols.has(sourceUrl.protocol)) throw new TypeError(`iframe \u4E0D\u5141\u8BB8\u4F7F\u7528 ${sourceUrl.protocol} \u534F\u8BAE`);
        const iframe = this.manager.documentRef.createElement("iframe");
        iframe.className = "cgowm-iframe";
        iframe.title = this.content.title || this.config.title || this.config.panelId;
        iframe.src = sourceUrl.href;
        iframe.loading = this.content.loading || "eager";
        iframe.referrerPolicy = this.content.referrerPolicy || "strict-origin-when-cross-origin";
        iframe.sandbox.value = this.content.sandbox || "allow-forms allow-scripts allow-same-origin allow-downloads";
        if (this.content.allow) iframe.allow = this.content.allow;
        const blocker = this.manager.documentRef.createElement("div");
        blocker.className = "cgowm-iframe-blocker";
        blocker.hidden = true;
        this.contentElement.append(iframe, blocker);
        this.iframe = iframe;
        this.iframeBlocker = blocker;
      }
    }
    publicContext() {
      return {
        key: this.key,
        instance: this,
        manager: this.manager.publicApi,
        contentElement: this.contentElement
      };
    }
    isEffectivelyVisible() {
      if (this.state.lifecycle === "destroyed" || this.state.lifecycle === "hidden") return false;
      const host = this.manager.getGroupHost(this.key);
      if (host && host !== this) {
        return host.isEffectivelyVisible() && this.manager.getGroupActiveKey(host.key) === this.key;
      }
      return !this.element.hidden && this.state.effectiveMode !== "none";
    }
    update(patch = {}) {
      if (this.state.lifecycle === "destroyed") return false;
      const prevBadge = this.config.badge;
      const prevUnavailable = this.config.unavailable;
      const next = normalizeConfig({ ...this.config, ...patch, content: this.content }, this.manager.host);
      if (next.key !== this.key) throw new Error("\u7A97\u53E3\u6CE8\u518C\u540E\u4E0D\u80FD\u4FEE\u6539 programId \u6216 panelId");
      const previousClassName = this.config.className;
      this.config = next;
      if (Object.hasOwn(patch, "className") && patch.className !== previousClassName) {
        String(previousClassName || "").split(/\s+/).filter(Boolean).forEach((name) => this.element.classList.remove(name));
        String(this.config.className || "").split(/\s+/).filter((name) => /^[a-zA-Z_][a-zA-Z0-9_-]*$/.test(name)).forEach((name) => this.element.classList.add(name));
      }
      if (Object.hasOwn(patch, "icon")) {
        this.renderIconVisual(this.iconElement, patch.icon);
      }
      if (patch.titleSvg) {
        const visualTitle = this.manager.documentRef.createElement("span");
        visualTitle.className = "cgowm-title-svg";
        if (appendSafeVisual(visualTitle, patch.titleSvg)) this.titleElement.replaceChildren(visualTitle);
      } else if (Object.hasOwn(patch, "title")) {
        this.titleElement.textContent = patch.title || this.config.panelId;
        this.element.setAttribute("aria-label", patch.title || this.config.panelId);
      }
      const badgeChanged = next.badge !== prevBadge;
      const unavailableChanged = next.unavailable !== prevUnavailable;
      if (this.badgeElement && (badgeChanged || Object.hasOwn(patch, "badge"))) {
        this.badgeElement.textContent = next.badge || "";
        this.badgeElement.hidden = !next.badge;
      }
      if (unavailableChanged || Object.hasOwn(patch, "unavailable")) {
        if (next.unavailable) this.element.dataset.unavailable = "true";
        else delete this.element.dataset.unavailable;
      }
      if (Object.hasOwn(patch, "showClose")) this.closeButton.hidden = !this.config.showClose;
      if (Object.hasOwn(patch, "showMinimize")) this.minimizeButton.hidden = !this.config.showMinimize;
      if (Object.hasOwn(patch, "mode") && patch.mode !== this.state.mode) this.setMode(patch.mode);
      this.applyResponsiveMode();
      this.manager.syncTabGroups();
      if (badgeChanged || unavailableChanged) {
        this.manager.syncSidebars();
        this.manager.syncMobileDock();
      }
      return true;
    }
    applyResponsiveMode() {
      if (this.state.lifecycle === "destroyed") return;
      const viewport = viewportOf(this.manager);
      const effectiveMode = viewport.width > this.config.mobileBreakpoint && this.config.desktopPresentation ? this.config.desktopPresentation : resolveEffectiveMode({ ...this.config, mode: this.state.mode }, viewport.width);
      if (effectiveMode === "none") {
        this.state.effectiveMode = "none";
        this.element.hidden = true;
        this.manager.syncSidebars();
        return;
      }
      if (effectiveMode === "sheet" && this.manager.isUnifiedMobileActive() && this.manager.isUnifiedMobileEligible(this)) {
        this.sheetController?.disconnect();
        this.sheetController = null;
        this.removeModalOverlay();
        this.state.effectiveMode = "sheet";
        this.element.dataset.mode = "sheet";
        this.element.hidden = true;
        this.clearFreeGeometry();
        this.manager.syncSidebars();
        this.manager.syncMobileDock();
        return;
      }
      this.state.effectiveMode = effectiveMode;
      this.applyMode(effectiveMode);
    }
    applyMode(mode) {
      const previousMode = this.element.dataset.mode;
      this.sheetController?.disconnect();
      this.sheetController = null;
      this.removeModalOverlay();
      this.element.dataset.mode = mode;
      this.element.classList.toggle("cgowm-window-maximized", this.state.maximized);
      this.titlebar.hidden = mode === "sheet" ? !this.config.mobileShowTitleBar : !this.config.showTitleBar;
      this.element.querySelector(".cgowm-grabber").hidden = mode !== "sheet" || !this.config.mobileGrabber;
      this.updateResizersVisibility(mode);
      this.maximizeButton.hidden = !this.config.showMaximize || mode !== "window";
      this.updateMinimizeButtonMeta();
      const host = this.manager.getGroupHost(this.key);
      const isSlaveInGroup = Boolean(host && host !== this);
      const isMinimizedHidden = this.state.lifecycle === "minimized" && ["hide", "statusbar"].includes(this.resolveMinimizeMode());
      if (!isSlaveInGroup && ["visible", "minimized"].includes(this.state.lifecycle) && mode !== "none" && !isMinimizedHidden) {
        this.element.hidden = false;
      }
      if (mode === "sidebar") {
        const sidebar = this.manager.ensureSidebar(this.state.sidebarSide);
        if (!isSlaveInGroup && this.element.parentNode !== sidebar.body) {
          moveElementBefore(sidebar.body, this.element, null);
        }
      } else if (mode === "embedded" && this.config.embeddedTarget) {
        const target = this.manager.documentRef.querySelector(this.config.embeddedTarget) || this.manager.root;
        if (this.element.parentNode !== target) {
          moveElementBefore(target, this.element, null);
        }
      } else if (this.element.parentNode !== this.manager.root) {
        moveElementBefore(this.manager.root, this.element, null);
      }
      if (mode === "modal") {
        this.element.style.setProperty("--cwm-modal-width", `${this.state.width || this.config.defaultWidth}px`);
        if (this.state.height && this.state.height !== "auto") {
          this.element.style.setProperty("--cwm-modal-height", `${this.state.height}px`);
        } else {
          this.element.style.removeProperty("--cwm-modal-height");
        }
      } else {
        this.element.style.removeProperty("--cwm-modal-width");
        this.element.style.removeProperty("--cwm-modal-height");
      }
      if (["float", "window", "sidebar"].includes(mode)) this.applyGeometry();
      else this.clearFreeGeometry();
      if (mode === "sheet") {
        this.sheetController = new SheetController(this);
        this.sheetController.connect();
      }
      if (mode === "modal" && ["visible", "minimized"].includes(this.state.lifecycle)) this.ensureModalOverlay();
      if (mode === "fullscreen") this.element.setAttribute("aria-modal", "true");
      else this.element.removeAttribute("aria-modal");
      this.manager.syncTabGroups();
      this.manager.syncSidebars();
      if (previousMode && previousMode !== mode) {
        this.manager.emitter.emit("modeChange", { key: this.key, mode, previousMode, instance: this });
      }
    }
    updateResizersVisibility(mode = this.state.effectiveMode) {
      const isCollapsed = this.state.lifecycle === "minimized" && this.resolveMinimizeMode() === "collapse";
      this.element.querySelectorAll(".cgowm-resizer").forEach((resizer) => {
        if (!this.config.resizable) {
          resizer.hidden = true;
          return;
        }
        const dir = resizer.dataset.direction;
        if (mode === "sidebar") {
          resizer.hidden = dir !== "s" || this.state.lifecycle === "minimized";
          return;
        }
        if (isCollapsed) {
          resizer.hidden = !["e", "w"].includes(dir);
          return;
        }
        resizer.hidden = ["sheet", "fullscreen", "embedded"].includes(mode);
      });
    }
    updateMinimizeButtonMeta() {
      if (!this.minimizeButton) return;
      const isCollapsed = this.state.lifecycle === "minimized";
      const isCollapseMode = this.resolveMinimizeMode() === "collapse";
      const iconName = isCollapsed ? "add" : "zoom-out";
      if (this.minimizeButton.dataset.iconName !== iconName) {
        renderCgoIcon(this.manager, this.minimizeButton, iconName, 13);
      }
      this.minimizeButton.hidden = !this.config.showMinimize || this.state.effectiveMode === "sheet";
      const label = isCollapseMode ? isCollapsed ? "\u5C55\u5F00" : "\u6298\u53E0" : isCollapsed ? "\u8FD8\u539F" : "\u6700\u5C0F\u5316";
      this.minimizeButton.setAttribute("aria-label", label);
      this.minimizeButton.title = label;
    }
    applyGeometry() {
      if (this.state.effectiveMode === "sidebar") {
        for (const property of ["left", "top", "right", "bottom", "width", "minWidth", "minHeight", "maxHeight", "transform"]) {
          this.element.style[property] = "";
        }
        const dockH = this.state.dockHeight;
        if (this.state.lifecycle !== "minimized" && Number.isFinite(Number(dockH)) && Number(dockH) >= this.config.minHeight) {
          this.element.style.height = `${Math.round(Number(dockH))}px`;
          this.element.classList.add("cgowm-has-dock-height");
        } else {
          this.element.style.height = "";
          this.element.classList.remove("cgowm-has-dock-height");
        }
        return;
      }
      this.element.classList.remove("cgowm-has-dock-height");
      this.element.style.left = `${this.state.x}px`;
      this.element.style.top = `${this.state.y}px`;
      this.element.style.width = safeCssLength(this.state.width, `${this.config.defaultWidth}px`);
      const workArea = this.manager.getWorkArea();
      const maxFloatH = Math.max(this.config.minHeight, (workArea.height || 800) - 16);
      if (this.state.lifecycle === "minimized" && this.resolveMinimizeMode() === "collapse") {
        this.element.style.height = "auto";
        this.element.style.minHeight = "0px";
        this.element.style.maxHeight = "";
      } else {
        this.element.style.height = safeCssLength(this.state.height);
        this.element.style.minHeight = `${this.config.minHeight}px`;
        this.element.style.maxHeight = `${Math.round(maxFloatH)}px`;
      }
      this.element.style.minWidth = `${this.config.minWidth}px`;
    }
    clearFreeGeometry() {
      this.element.classList.remove("cgowm-has-dock-height");
      for (const property of ["left", "top", "right", "bottom", "width", "height", "minWidth", "minHeight", "maxHeight", "transform"]) {
        this.element.style[property] = "";
      }
    }
    open(options = {}) {
      if (this.state.lifecycle === "destroyed") throw new Error(`\u7A97\u53E3 ${this.key} \u5DF2\u9500\u6BC1`);
      this.previousFocus = this.manager.documentRef.activeElement;
      const restoreMinimized = options.restoreLifecycle && this.state.lifecycle === "minimized";
      this.state.lifecycle = restoreMinimized ? "minimized" : "visible";
      const host = this.manager.getGroupHost(this.key);
      let groupRevealTarget = null;
      if (host && host !== this && !options.restoreLifecycle) {
        this.manager.setGroupActiveTab(host.key, this.key, { scrollIntoView: false });
        if (host.state.lifecycle === "minimized") {
          host.restore({ scrollIntoView: false });
        }
        groupRevealTarget = host;
      }
      const handledByUnifiedMobile = this.manager.isUnifiedMobileActive() && this.manager.isUnifiedMobileEligible(this);
      this.element.hidden = handledByUnifiedMobile || this.state.effectiveMode === "none";
      this.element.classList.toggle("cgowm-minimized", restoreMinimized);
      this.contentElement.hidden = !handledByUnifiedMobile && restoreMinimized && this.resolveMinimizeMode() === "collapse";
      this.applyResponsiveMode();
      if (!handledByUnifiedMobile && !restoreMinimized && ["float", "window"].includes(this.state.effectiveMode)) {
        this.keepInBounds({ persist: false });
      }
      if (!handledByUnifiedMobile) {
        this.bringToFront();
      }
      this.updateMinimizeButtonMeta();
      this.updateResizersVisibility();
      this.manager.syncSidebars();
      this.manager.syncTabGroups();
      this.manager.reflowStacks();
      if (groupRevealTarget && !handledByUnifiedMobile && options.scrollIntoView !== false && groupRevealTarget.state.effectiveMode === "sidebar" && groupRevealTarget.state.lifecycle === "visible") {
        this.manager.scrollSidebarPanelIntoView(groupRevealTarget, { mode: "reveal" });
      }
      if (handledByUnifiedMobile) {
        if (options.focusMobile === true) {
          this.manager.setActiveMobilePanel(this.key, { expandIfCollapsed: true, persist: true });
        } else {
          this.manager.syncMobileDock();
        }
      }
      this.persist();
      this.manager.emitter.emit("open", { key: this.key, instance: this });
      if (!handledByUnifiedMobile && ["modal", "fullscreen"].includes(this.state.effectiveMode)) {
        const focusable = getFocusableElements(this.element);
        (focusable[0] || this.element).focus({ preventScroll: true });
      }
      return this;
    }
    close() {
      if (this.state.lifecycle === "destroyed") return false;
      this.removeMinimizedItem();
      if (this.manager.mobileDock?.hostedKey === this.key) {
        this.manager.releaseMobileDockHostedContent();
      }
      const wasGrouped = this.manager.isWindowGrouped(this.key);
      if (wasGrouped) {
        this.manager.removeWindowFromGroup(this.key, { sync: false });
      }
      this.manager.detachWindowFromStack(this.key, { sync: false });
      this.state.lifecycle = "hidden";
      this.element.hidden = true;
      this.removeModalOverlay();
      this.element.classList.remove("cgowm-minimized");
      this.contentElement.hidden = false;
      this.manager.syncTabGroups();
      this.manager.syncSidebars();
      this.manager.syncMobileDock();
      this.manager.reflowStacks();
      this.persist();
      this.manager.emitter.emit("close", { key: this.key, instance: this });
      this.restorePreviousFocus();
      return true;
    }
    destroy() {
      if (this.state.lifecycle === "destroyed") return false;
      if (this.manager.mobileDock?.hostedKey === this.key) {
        this.manager.releaseMobileDockHostedContent();
      }
      this.sheetController?.disconnect();
      this.abortController.abort();
      this.removeMinimizedItem();
      this.removeModalOverlay();
      this.manager.removeWindowFromGroup(this.key, { sync: false });
      this.manager.detachWindowFromStack(this.key, { sync: false });
      try {
        this.contentCleanup?.();
        this.content.unmount?.(this.contentElement, this.publicContext());
      } catch (error) {
        this.manager.reportError(error, { phase: "unmount", key: this.key });
      }
      if (this.content.kind === "element" && this.originalContentLocation?.parent?.isConnected) {
        const { parent, nextSibling } = this.originalContentLocation;
        if (nextSibling?.parentNode === parent) parent.insertBefore(this.content.element, nextSibling);
        else parent.appendChild(this.content.element);
      }
      this.element.remove();
      this.state.lifecycle = "destroyed";
      this.manager.instances.delete(this.key);
      this.manager.syncTabGroups();
      this.manager.syncSidebars();
      this.manager.syncMobileDock();
      this.manager.reflowStacks();
      this.manager.emitter.emit("destroy", { key: this.key });
      this.restorePreviousFocus();
      return true;
    }
    resolveMinimizeMode() {
      const mode = this.state.effectiveMode;
      if (mode === "sidebar") return "collapse";
      if (this.config.minimizeMode === "statusbar") {
        return this.manager.documentRef.querySelector(this.config.statusBarTarget) ? "statusbar" : "collapse";
      }
      return this.config.minimizeMode;
    }
    minimize(options = {}) {
      if (this.state.lifecycle === "destroyed") return false;
      const minimizeMode = this.resolveMinimizeMode();
      this.state.lifecycle = "minimized";
      this.element.classList.add("cgowm-minimized");
      if (minimizeMode === "hide") this.element.hidden = true;
      if (minimizeMode === "collapse") {
        this.contentElement.hidden = true;
        for (const child of this.element.querySelectorAll(":scope > .cgowm-content")) {
          child.hidden = true;
        }
      }
      if (minimizeMode === "statusbar") {
        this.element.hidden = true;
        this.createMinimizedItem();
      }
      this.updateMinimizeButtonMeta();
      this.updateResizersVisibility();
      this.applyGeometry();
      this.manager.syncSidebars();
      this.manager.reflowStacks();
      if (options.persist !== false) this.persist();
      this.manager.emitter.emit("minimizedChange", { key: this.key, minimized: true, minimizeMode, instance: this });
      return true;
    }
    restore(options = {}) {
      if (this.state.lifecycle !== "minimized") return this.open(options);
      this.removeMinimizedItem();
      this.state.lifecycle = "visible";
      this.element.hidden = this.state.effectiveMode === "none";
      this.element.classList.remove("cgowm-minimized");
      this.contentElement.hidden = false;
      if (this.state.effectiveMode === "modal") this.ensureModalOverlay();
      this.updateMinimizeButtonMeta();
      this.updateResizersVisibility();
      this.applyGeometry();
      this.manager.syncTabGroups();
      this.manager.syncSidebars();
      this.keepInBounds();
      this.manager.reflowStacks();
      this.bringToFront();
      this.persist();
      this.manager.emitter.emit("minimizedChange", { key: this.key, minimized: false, instance: this });
      if (options.scrollIntoView !== false && this.state.effectiveMode === "sidebar") {
        this.manager.scrollSidebarPanelIntoView(this, { mode: "reveal" });
      }
      return true;
    }
    createMinimizedItem() {
      if (this.minimizedItem) return;
      const target = this.manager.documentRef.querySelector(this.config.statusBarTarget);
      if (!target) return;
      const item = this.manager.documentRef.createElement("button");
      item.type = "button";
      item.className = "cgowm-minimized-item";
      item.dataset.cgowmKey = this.key;
      item.textContent = this.config.shortTitle || this.config.title || this.config.panelId;
      item.addEventListener("click", () => this.restore());
      target.appendChild(item);
      this.minimizedItem = item;
    }
    removeMinimizedItem() {
      this.minimizedItem?.remove();
      this.minimizedItem = null;
    }
    setMode(mode, options = {}) {
      if (this.state.lifecycle === "destroyed") return false;
      if (!this.config.allowModes.includes(mode)) return false;
      if (mode === "window" && this.manager.host.environment !== "desktop") return false;
      const previousMode = this.state.mode;
      const previousSide = this.state.sidebarSide;
      this.state.mode = mode;
      if (options.side === "left" || options.side === "right") this.state.sidebarSide = options.side;
      if (mode === "sidebar") {
        this.manager.detachWindowFromStack(this.key, { sync: false });
        this.manager.moveGroupMembersMode(this.key, "sidebar", this.state.sidebarSide);
        if (Number.isFinite(options.insertIndex)) {
          this.manager.insertInSidebarOrder(this.state.sidebarSide, this.key, options.insertIndex);
        } else if (previousMode !== "sidebar" || previousSide !== this.state.sidebarSide) {
          this.manager.ensureInSidebarOrder(this.state.sidebarSide, this.key);
        }
        if (previousSide !== this.state.sidebarSide) {
          this.manager.removeFromSidebarOrder(previousSide, this.key);
        }
      } else if (previousMode === "sidebar") {
        this.manager.removeFromSidebarOrder(previousSide, this.key);
        this.manager.moveGroupMembersMode(this.key, mode, this.state.sidebarSide);
      }
      this.applyResponsiveMode();
      if (mode === "float") this.keepInBounds({ persist: false });
      this.manager.reflowStacks();
      this.persist();
      if (previousMode !== mode || mode === "sidebar" && previousSide !== this.state.sidebarSide) {
        this.manager.emitter.emit("modeChange", { key: this.key, mode, previousMode, side: this.state.sidebarSide, instance: this });
      }
      return true;
    }
    setMobileDetent(detent) {
      if (!this.config.mobileDetents.includes(detent)) return false;
      const previousDetent = this.state.mobileDetent;
      this.state.mobileDetent = detent;
      this.sheetController?.apply(detent, true);
      this.persist();
      if (previousDetent !== detent) {
        this.manager.emitter.emit("detentChange", { key: this.key, detent, previousDetent, dragging: false, instance: this });
      }
      return true;
    }
    bringToFront() {
      if (this.state.lifecycle === "destroyed") return false;
      const prevKey = this.manager.activeKey;
      if (prevKey && prevKey !== this.key) {
        const prevInst = this.manager.get(prevKey);
        if (prevInst?.element?.dataset) delete prevInst.element.dataset.active;
        const prevHost = this.manager.getGroupHost(prevKey);
        if (prevHost?.element?.dataset) delete prevHost.element.dataset.active;
      }
      const zIndex = this.manager.nextZ(this.config.zGroup);
      this.element.style.zIndex = String(zIndex);
      if (this.modalOverlay) this.modalOverlay.style.zIndex = String(Math.max(0, zIndex - 1));
      const activeHost = this.manager.getGroupHost(this.key) || this;
      if (activeHost.element?.dataset) activeHost.element.dataset.active = "true";
      this.manager.activeKey = this.key;
      this.manager.emitter.emit("focus", { key: this.key, instance: this });
      return true;
    }
    keepInBounds(options = {}) {
      if (!["float", "window"].includes(this.state.effectiveMode) || this.state.maximized) return;
      const workArea = this.manager.getWorkArea();
      const rect = this.element.getBoundingClientRect();
      const measuredW = rect.width || Number(this.state.width) || this.config.defaultWidth;
      const titleH = this.titlebar.offsetHeight || 32;
      const maxX = Math.max(0, workArea.viewportWidth - Math.min(measuredW, workArea.viewportWidth));
      const minY = workArea.top;
      const maxY = Math.max(minY, workArea.bottom - Math.min(titleH, Math.max(32, workArea.bottom - minY)));
      this.state.x = clamp(this.state.x, 0, maxX);
      this.state.y = clamp(this.state.y, minY, maxY);
      this.applyGeometry();
      if (options.persist !== false) this.persist();
    }
    handleTabstripPointerDown(event) {
      const closeEl = event.target.closest(".cgowm-tab-close");
      if (closeEl) {
        event.stopPropagation();
        event.preventDefault();
        const tabKey = closeEl.closest(".cgowm-tab")?.dataset.tabKey;
        if (tabKey) this.manager.get(tabKey)?.close();
        return;
      }
      const tabBtn = event.target.closest(".cgowm-tab");
      if (tabBtn) {
        const tabKey = tabBtn.dataset.tabKey;
        if (tabKey && event.button === 0) {
          this.startTabInteraction(event, tabBtn, tabKey);
          return;
        }
      }
      this.startDrag(event, this.tabstrip);
    }
    startTabInteraction(event, tabBtn, tabKey) {
      if (event.button !== 0) return;
      event.preventDefault();
      this.bringToFront();
      const titleRect = rectOf(this.titlebar);
      const startX = event.clientX;
      const startY = event.clientY;
      const wasActive = this.manager.getGroupActiveKey(this.key) === tabKey;
      let moved = false;
      let detached = false;
      const doc = this.manager.documentRef;
      const cleanup = () => {
        doc.removeEventListener("pointermove", onMove);
        doc.removeEventListener("pointerup", onUp);
        doc.removeEventListener("pointercancel", onUp);
      };
      const onMove = (moveEvent) => {
        const dx = moveEvent.clientX - startX;
        const dy = moveEvent.clientY - startY;
        if (!moved && Math.hypot(dx, dy) < 6) return;
        moved = true;
        const outsideTitlebar = moveEvent.clientY < titleRect.top - 16 || moveEvent.clientY > titleRect.bottom + 16 || moveEvent.clientX < titleRect.left - 18 || moveEvent.clientX > titleRect.right + 18;
        if (outsideTitlebar && !detached) {
          detached = true;
          cleanup();
          const detachedWin = this.manager.detachTabWindow(tabKey, moveEvent.clientX, moveEvent.clientY);
          if (detachedWin) {
            detachedWin.beginDetachedDrag(moveEvent);
          }
        }
      };
      const onUp = () => {
        cleanup();
        if (!moved) {
          if (this.state.lifecycle === "minimized") {
            this.manager.setGroupActiveTab(this.key, tabKey, { scrollIntoView: false });
            this.restore();
          } else if (!wasActive) {
            this.manager.setGroupActiveTab(this.key, tabKey);
          } else if (this.state.effectiveMode === "sidebar") {
            this.minimize();
          }
        }
      };
      tabBtn.setPointerCapture?.(event.pointerId);
      doc.addEventListener("pointermove", onMove, { passive: false });
      doc.addEventListener("pointerup", onUp);
      doc.addEventListener("pointercancel", onUp);
    }
    beginDetachedDrag(event) {
      const rect = this.element.getBoundingClientRect();
      this.dragSession = {
        pointerId: event.pointerId,
        startClientX: event.clientX,
        startClientY: event.clientY,
        startWinX: this.state.x,
        startWinY: this.state.y,
        offsetX: Math.min(Math.max(40, Math.round(rect.width / 2)), Math.max(40, rect.width - 20)),
        offsetY: 14,
        startedInSidebar: false,
        sidebarSide: this.state.sidebarSide,
        sidebarRect: null,
        detached: true,
        hasMoved: true,
        stackKeys: [this.key],
        stackStartOffsets: [],
        groupDropTarget: null,
        stackDropTarget: null,
        sidebarInsertIndex: -1
      };
      this.manager.setAllIframeBlockers(true);
      this.element.dataset.dragging = "true";
      this.bringToFront();
      const doc = this.manager.documentRef;
      this.boundDragMove = (moveEvent) => this.onDrag(moveEvent);
      this.boundDragEnd = (endEvent) => this.endDrag(endEvent);
      doc.addEventListener("pointermove", this.boundDragMove, { passive: false });
      doc.addEventListener("pointerup", this.boundDragEnd);
      doc.addEventListener("pointercancel", this.boundDragEnd);
      this.manager.emitter.emit("dragStart", { key: this.key, instance: this });
    }
    startDrag(event, captureTarget = this.dragHandle) {
      if (event.button !== 0 || event.target.closest(".cgowm-controls")) return;
      if (!["float", "window", "sidebar"].includes(this.state.effectiveMode) || this.state.maximized) return;
      event.preventDefault();
      const rect = this.element.getBoundingClientRect();
      const startedInSidebar = this.state.effectiveMode === "sidebar";
      const sidebarObj = startedInSidebar ? this.manager.sidebars.get(this.state.sidebarSide) : null;
      const sidebarRect = sidebarObj ? sidebarObj.element.getBoundingClientRect() : null;
      const stack = this.state.effectiveMode === "float" ? this.manager.getStackForWindow(this.key) : null;
      const isStackHead = stack && stack.keys[0] === this.key;
      const stackKeys = isStackHead ? [...stack.keys] : [this.key];
      const stackStartOffsets = stackKeys.slice(1).map((memberKey) => {
        const member = this.manager.get(memberKey);
        return { key: memberKey, dx: (member?.state.x ?? this.state.x) - this.state.x, dy: (member?.state.y ?? this.state.y) - this.state.y };
      });
      this.dragSession = {
        pointerId: event.pointerId,
        startClientX: event.clientX,
        startClientY: event.clientY,
        startWinX: this.state.x,
        startWinY: this.state.y,
        offsetX: event.clientX - rect.left,
        offsetY: event.clientY - rect.top,
        startedInSidebar,
        sidebarSide: this.state.sidebarSide,
        sidebarRect,
        detached: false,
        hasMoved: false,
        stackKeys,
        stackStartOffsets,
        groupDropTarget: null,
        stackDropTarget: null,
        sidebarInsertIndex: -1
      };
      this.bringToFront();
      captureTarget.setPointerCapture?.(event.pointerId);
      const doc = this.manager.documentRef;
      this.boundDragMove = (moveEvent) => this.onDrag(moveEvent);
      this.boundDragEnd = (endEvent) => this.endDrag(endEvent);
      doc.addEventListener("pointermove", this.boundDragMove, { passive: false });
      doc.addEventListener("pointerup", this.boundDragEnd);
      doc.addEventListener("pointercancel", this.boundDragEnd);
    }
    onDrag(event) {
      const session = this.dragSession;
      if (!session) return;
      event.preventDefault();
      const moveDist = Math.hypot(event.clientX - session.startClientX, event.clientY - session.startClientY);
      if (!session.hasMoved) {
        if (moveDist < 5) return;
        session.hasMoved = true;
        this.manager.setAllIframeBlockers(true);
        this.element.dataset.dragging = "true";
        this.manager.emitter.emit("dragStart", { key: this.key, instance: this });
        if (!session.startedInSidebar && this.manager.getStackForWindow(this.key) && session.stackKeys.length === 1) {
          this.manager.detachWindowFromStack(this.key);
        }
      }
      if (session.startedInSidebar && !session.detached) {
        const sr = session.sidebarRect;
        const leaveMargin = 28;
        const outOfSidebar = sr ? session.sidebarSide === "left" ? event.clientX > sr.right + leaveMargin : event.clientX < sr.left - leaveMargin : Math.abs(event.clientX - session.startClientX) > 36;
        if (!outOfSidebar) {
          this.manager.clearDropTargets();
          const dropTarget = this.manager.findSidebarDropTarget(this, session.sidebarSide, event.clientX, event.clientY);
          session.groupDropTarget = dropTarget.groupTargetKey || null;
          session.sidebarInsertIndex = dropTarget.insertIndex;
          return;
        }
        session.detached = true;
        this.manager.hideSidebarDropIndicator();
        this.manager.clearDropTargets();
        const workArea2 = this.manager.getWorkArea();
        const targetWidth = this.state.width || this.config.defaultWidth;
        this.state.x = clamp(event.clientX - Math.round(targetWidth / 2), 0, Math.max(0, workArea2.viewportWidth - targetWidth));
        this.state.y = clamp(event.clientY - 16, workArea2.top, Math.max(workArea2.top, workArea2.bottom - 36));
        session.offsetX = Math.min(Math.round(targetWidth / 2), Math.max(20, targetWidth - 20));
        session.offsetY = 16;
        this.setMode("float");
      }
      if (!["float", "window"].includes(this.state.effectiveMode)) return;
      const workArea = this.manager.getWorkArea();
      const rawX = event.clientX - session.offsetX;
      const rawY = Math.max(workArea.top, event.clientY - session.offsetY);
      const rect = this.element.getBoundingClientRect();
      const excludeKeys = new Set(session.stackKeys);
      const disableSnap = event.ctrlKey || event.altKey;
      let nextX = rawX;
      let nextY = rawY;
      let snapped = false;
      if (!disableSnap && this.state.effectiveMode === "float") {
        const otherRects = this.manager.getVisibleFloatingRects(excludeKeys);
        const snapResult = snapFloatingRect(
          { x: rawX, y: rawY, width: rect.width || this.state.width, height: rect.height || 120 },
          otherRects,
          workArea,
          this.manager.host.snapThreshold ?? DEFAULT_SNAP_THRESHOLD
        );
        nextX = snapResult.x;
        nextY = snapResult.y;
        snapped = snapResult.snapped;
      } else {
        nextX = clamp(rawX, 0, Math.max(0, workArea.viewportWidth - (rect.width || this.state.width)));
        nextY = clamp(rawY, workArea.top, Math.max(workArea.top, workArea.bottom - 32));
      }
      this.state.x = nextX;
      this.state.y = nextY;
      this.element.dataset.snapped = snapped ? "true" : "false";
      this.applyGeometry();
      for (const follower of session.stackStartOffsets) {
        const member = this.manager.get(follower.key);
        if (!member) continue;
        member.state.x = nextX + follower.dx;
        member.state.y = nextY + follower.dy;
        member.applyGeometry();
      }
      const sideDrop = this.manager.updateHotZonePreview(event.clientX, event.clientY, this);
      if (sideDrop) {
        this.manager.clearDropTargets();
        session.groupDropTarget = null;
        session.stackDropTarget = null;
        session.sidebarInsertIndex = sideDrop.insertIndex;
      } else {
        const dropInfo = this.manager.updateFloatingDropTargets(this, event.clientX, event.clientY, excludeKeys);
        session.groupDropTarget = dropInfo.groupTargetKey;
        session.stackDropTarget = dropInfo.stackTargetKey;
        session.sidebarInsertIndex = -1;
      }
      this.manager.emitter.emit("drag", { key: this.key, x: this.state.x, y: this.state.y, clientX: event.clientX, clientY: event.clientY, instance: this });
    }
    endDrag(event) {
      const session = this.dragSession;
      if (!session) return;
      const doc = this.manager.documentRef;
      doc.removeEventListener("pointermove", this.boundDragMove);
      doc.removeEventListener("pointerup", this.boundDragEnd);
      doc.removeEventListener("pointercancel", this.boundDragEnd);
      this.dragSession = null;
      delete this.element.dataset.dragging;
      delete this.element.dataset.snapped;
      this.manager.setAllIframeBlockers(false);
      this.manager.hideHotZonePreview();
      this.manager.hideSidebarDropIndicator();
      this.manager.clearDropTargets();
      if (!session.hasMoved) {
        if (session.startedInSidebar && this.config.showMinimize && this.resolveMinimizeMode() === "collapse") {
          if (this.state.lifecycle === "minimized") this.restore();
          else this.minimize();
        }
        return;
      }
      if (event.type !== "pointercancel") {
        if (session.groupDropTarget) {
          const target = this.manager.get(session.groupDropTarget);
          if (target) {
            this.manager.groupWindows(target.key, this.key);
            this.manager.emitter.emit("dragEnd", { key: this.key, clientX: event.clientX, clientY: event.clientY, instance: this });
            return;
          }
        }
        if (session.startedInSidebar && !session.detached) {
          this.manager.insertInSidebarOrder(session.sidebarSide, this.key, session.sidebarInsertIndex);
          this.manager.syncSidebars();
          this.persist();
          this.manager.emitter.emit("dragEnd", { key: this.key, clientX: event.clientX, clientY: event.clientY, instance: this });
          return;
        }
        const sideDrop = this.config.allowModes.includes("sidebar") ? this.manager.detectSidebarDropZone(event.clientX, event.clientY, this) : null;
        if (sideDrop) {
          this.setMode("sidebar", { side: sideDrop.side, insertIndex: sideDrop.insertIndex });
          if (this.manager.isSingleSidebarActive()) {
            this.manager.activateSidebar(sideDrop.side, { persist: true });
          }
          this.manager.emitter.emit("dragEnd", { key: this.key, clientX: event.clientX, clientY: event.clientY, instance: this });
          return;
        }
        if (session.stackDropTarget && this.state.effectiveMode === "float") {
          this.manager.attachWindowToStack(session.stackDropTarget, this.key);
          this.manager.emitter.emit("dragEnd", { key: this.key, clientX: event.clientX, clientY: event.clientY, instance: this });
          return;
        }
      }
      this.keepInBounds();
      for (const follower of session.stackStartOffsets) {
        this.manager.get(follower.key)?.keepInBounds();
      }
      this.persist();
      this.manager.emitter.emit("dragEnd", { key: this.key, clientX: event.clientX, clientY: event.clientY, instance: this });
    }
    startResize(event, direction) {
      const mode = this.state.effectiveMode;
      if (event.button !== 0 || !this.config.resizable) return;
      if (!["float", "window", "sidebar", "modal"].includes(mode)) return;
      event.preventDefault();
      event.stopPropagation();
      const rect = this.element.getBoundingClientRect();
      this.resizeSession = { direction, mode, startX: event.clientX, startY: event.clientY, rect };
      this.manager.setAllIframeBlockers(true);
      this.element.dataset.resizing = direction;
      const doc = this.manager.documentRef;
      this.boundResizeMove = (moveEvent) => this.onResize(moveEvent);
      this.boundResizeEnd = () => this.endResize();
      doc.addEventListener("pointermove", this.boundResizeMove, { passive: false });
      doc.addEventListener("pointerup", this.boundResizeEnd);
      doc.addEventListener("pointercancel", this.boundResizeEnd);
    }
    onResize(event) {
      const session = this.resizeSession;
      if (!session) return;
      event.preventDefault();
      const viewport = viewportOf(this.manager);
      const workArea = this.manager.getWorkArea();
      const dx = event.clientX - session.startX;
      const dy = event.clientY - session.startY;
      if (session.mode === "sidebar") {
        const nextHeight = clamp(Math.round(session.rect.height + dy), this.config.minHeight, Math.max(this.config.minHeight, workArea.height));
        this.state.dockHeight = nextHeight;
        this.manager.setDockHeight(this.key, nextHeight);
        this.applyGeometry();
        this.manager.emitter.emit("resize", { key: this.key, dockHeight: nextHeight, instance: this });
        return;
      }
      if (session.mode === "modal") {
        const hasVertical2 = session.direction.includes("s") || session.direction.includes("n");
        const hasHorizontal2 = session.direction.includes("e") || session.direction.includes("w");
        let nextW = Number(session.rect.width);
        let nextH = Number(session.rect.height);
        if (session.direction.includes("e")) nextW = session.rect.width + dx * 2;
        if (session.direction.includes("w")) nextW = session.rect.width - dx * 2;
        if (session.direction.includes("s")) nextH = session.rect.height + dy * 2;
        if (session.direction.includes("n")) nextH = session.rect.height - dy * 2;
        nextW = clamp(Math.round(nextW), this.config.minWidth, Math.floor(viewport.width * 0.94));
        nextH = clamp(Math.round(nextH), this.config.minHeight, Math.floor(viewport.height * 0.9));
        this.state.width = nextW;
        this.element.style.setProperty("--cwm-modal-width", `${nextW}px`);
        if (hasVertical2) {
          this.state.height = nextH;
          this.element.style.setProperty("--cwm-modal-height", `${nextH}px`);
        } else if (hasHorizontal2 && this.content.kind !== "iframe" && this.config.autoHeight !== false) {
          this.state.height = "auto";
          this.element.style.removeProperty("--cwm-modal-height");
        }
        this.manager.emitter.emit("resize", { key: this.key, width: nextW, height: this.state.height, instance: this });
        return;
      }
      const hasVertical = session.direction.includes("s") || session.direction.includes("n");
      const hasHorizontal = session.direction.includes("e") || session.direction.includes("w");
      let { left: x, top: y, width, height } = session.rect;
      if (session.direction.includes("e")) width = clamp(session.rect.width + dx, this.config.minWidth, viewport.width - x);
      if (session.direction.includes("s")) height = clamp(session.rect.height + dy, this.config.minHeight, workArea.bottom - y);
      if (session.direction.includes("w")) {
        width = clamp(session.rect.width - dx, this.config.minWidth, session.rect.right);
        x = session.rect.right - width;
      }
      if (session.direction.includes("n")) {
        const maxH = Math.max(this.config.minHeight, session.rect.bottom - workArea.top);
        height = clamp(session.rect.height - dy, this.config.minHeight, maxH);
        y = session.rect.bottom - height;
      }
      this.state.x = Math.round(x);
      this.state.y = Math.round(y);
      this.state.width = Math.round(width);
      if (hasVertical) {
        this.state.height = Math.round(height);
      } else if (hasHorizontal && this.content.kind !== "iframe" && this.config.autoHeight !== false) {
        this.state.height = "auto";
      }
      this.applyGeometry();
      if (this.state.height === "auto" && !hasVertical) {
        const actualRect = this.element.getBoundingClientRect();
        if (actualRect.height > 0 && actualRect.bottom > workArea.bottom - 8 && this.state.y > workArea.top + 8) {
          this.state.y = Math.max(
            Math.round(workArea.top + 8),
            Math.round(workArea.bottom - 8 - actualRect.height)
          );
          this.element.style.top = `${this.state.y}px`;
        }
      }
      this.manager.reflowStacks();
      this.manager.emitter.emit("resize", { key: this.key, x: this.state.x, y: this.state.y, width: this.state.width, height: this.state.height, instance: this });
    }
    endResize() {
      if (!this.resizeSession) return;
      const doc = this.manager.documentRef;
      doc.removeEventListener("pointermove", this.boundResizeMove);
      doc.removeEventListener("pointerup", this.boundResizeEnd);
      doc.removeEventListener("pointercancel", this.boundResizeEnd);
      this.resizeSession = null;
      delete this.element.dataset.resizing;
      this.manager.setAllIframeBlockers(false);
      this.persist();
      this.manager.emitter.emit("resizeEnd", { key: this.key, instance: this });
    }
    toggleMaximize() {
      if (this.state.effectiveMode !== "window") return false;
      if (!this.state.maximized) {
        this.maximizeSnapshot = {
          x: this.state.x,
          y: this.state.y,
          width: this.state.width,
          height: this.state.height
        };
        this.state.maximized = true;
        this.element.classList.add("cgowm-window-maximized");
        this.clearFreeGeometry();
        renderCgoIcon(this.manager, this.maximizeButton, "fullscn-exit", 13);
        this.maximizeButton.hidden = !this.config.showMaximize || this.state.effectiveMode !== "window";
        this.maximizeButton.setAttribute("aria-label", "\u8FD8\u539F");
        this.maximizeButton.title = "\u8FD8\u539F";
      } else {
        Object.assign(this.state, this.maximizeSnapshot || {});
        this.state.maximized = false;
        this.element.classList.remove("cgowm-window-maximized");
        this.applyGeometry();
        renderCgoIcon(this.manager, this.maximizeButton, "fullscn", 13);
        this.maximizeButton.hidden = !this.config.showMaximize || this.state.effectiveMode !== "window";
        this.maximizeButton.setAttribute("aria-label", "\u6700\u5927\u5316");
        this.maximizeButton.title = "\u6700\u5927\u5316";
      }
      this.persist();
      this.manager.emitter.emit("maximizeChange", { key: this.key, maximized: this.state.maximized, instance: this });
      return true;
    }
    ensureModalOverlay() {
      if (this.modalOverlay) return;
      const overlay = this.manager.documentRef.createElement("div");
      overlay.className = "cgowm-modal-overlay";
      overlay.dataset.cgowmKey = this.key;
      overlay.addEventListener("pointerdown", () => {
        if (this.config.closeOnOverlay) this.close();
      });
      this.manager.root.insertBefore(overlay, this.element);
      this.modalOverlay = overlay;
      const zIndex = Number.parseInt(this.element.style.zIndex, 10);
      if (Number.isFinite(zIndex)) overlay.style.zIndex = String(Math.max(0, zIndex - 1));
    }
    removeModalOverlay() {
      this.modalOverlay?.remove();
      this.modalOverlay = null;
    }
    trapFocus(event) {
      if (event.key !== "Tab" || !["modal", "fullscreen"].includes(this.state.effectiveMode)) return;
      const focusable = getFocusableElements(this.element);
      if (!focusable.length) {
        event.preventDefault();
        this.element.focus();
        return;
      }
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (event.shiftKey && this.manager.documentRef.activeElement === first) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && this.manager.documentRef.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    }
    restorePreviousFocus() {
      if (this.previousFocus?.isConnected && typeof this.previousFocus.focus === "function") {
        this.previousFocus.focus({ preventScroll: true });
      }
      this.previousFocus = null;
    }
    persist() {
      writeWindowState(this.manager.storage, makeStorageKey(this.manager.host.hostId, this.key), this.state, this.config);
    }
    snapshot() {
      return {
        key: this.key,
        config: this.config,
        state: { ...this.state },
        element: this.element,
        contentElement: this.contentElement
      };
    }
  };
  var CgoWindowManager = class {
    constructor(options = {}) {
      const windowRef = options.window || globalThis.window;
      const documentRef = options.document || windowRef?.document || globalThis.document;
      if (!windowRef || !documentRef) throw new Error("CGoWM \u9700\u8981\u6D4F\u89C8\u5668 window \u548C document");
      this.windowRef = windowRef;
      this.documentRef = documentRef;
      this.storage = options.storage === null ? null : options.storage || windowRef.localStorage;
      this.instances = /* @__PURE__ */ new Map();
      this.sidebars = /* @__PURE__ */ new Map();
      this.zCounters = new Map(Object.entries(Z_GROUP_BASE));
      this.activeKey = null;
      this.initialized = false;
      this.emitter = new EventEmitter((error, context) => this.reportError(error, { phase: "event", ...context }));
      this.remoteHandler = null;
      this.workspaceState = null;
      this.workspaceStorageKey = null;
      this.mobileWorkspaceState = null;
      this.mobileWorkspaceStorageKey = null;
      this.mobileDock = null;
      this.userSelectedMobilePanel = false;
      this.addons = new CgoAddonManager(this);
      this.sidebarResizeSession = null;
      this.sidebarDropIndicator = null;
      this.railTooltip = null;
      this.railFlashTimer = null;
      this.railFlashEl = null;
      this.sidebarScrollSeq = 0;
      this.lastViewportSize = { width: 0, height: 0 };
      this.lastViewportTier = null;
      this.viewportCleanups = [];
      this.mobileDockSettleRaf = null;
      this.boundResize = () => this.handleViewportResize();
      this.boundKeydown = (event) => this.handleKeydown(event);
    }
    init(hostConfig = {}) {
      if (this.initialized) {
        if (hostConfig && Object.keys(hostConfig).length > 0) {
          this.configureHost(hostConfig);
        }
        return this.publicApi;
      }
      const rawWidths = hostConfig.defaultSidebarWidth;
      const defaultLeftW = typeof rawWidths === "object" ? rawWidths?.left ?? DEFAULT_SIDEBAR_WIDTH : rawWidths ?? DEFAULT_SIDEBAR_WIDTH;
      const defaultRightW = typeof rawWidths === "object" ? rawWidths?.right ?? DEFAULT_SIDEBAR_WIDTH : rawWidths ?? DEFAULT_SIDEBAR_WIDTH;
      this.host = {
        hostId: hostConfig.hostId || hostConfig.programId || "cgo",
        programId: hostConfig.programId || hostConfig.hostId || "cgo",
        environment: hostConfig.environment || "web",
        mobileBreakpoint: hostConfig.mobileBreakpoint || DEFAULT_MOBILE_BREAKPOINT,
        singleSidebarMaxWidth: Number(hostConfig.singleSidebarMaxWidth) || 0,
        mobileWorkspace: hostConfig.mobileWorkspace || "individual",
        mobileDefaultDetent: hostConfig.mobileDefaultDetent || "half",
        mobileDefaultPanel: hostConfig.mobileDefaultPanel || null,
        hotZone: hostConfig.hotZone ?? DEFAULT_HOT_ZONE,
        snapThreshold: hostConfig.snapThreshold ?? DEFAULT_SNAP_THRESHOLD,
        minSidebarWidth: hostConfig.minSidebarWidth ?? MIN_SIDEBAR_WIDTH,
        maxSidebarWidth: hostConfig.maxSidebarWidth ?? MAX_SIDEBAR_WIDTH,
        sidebarResizable: hostConfig.sidebarResizable ?? Boolean(hostConfig.sidebarTargets),
        sidebarTargets: hostConfig.sidebarTargets || null,
        defaultSidebarOrder: hostConfig.defaultSidebarOrder || { left: [], right: [] },
        workAreaInsets: hostConfig.workAreaInsets || { top: 0, bottom: 0 },
        remoteEnabled: false,
        ...hostConfig,
        defaultSidebarWidth: { left: defaultLeftW, right: defaultRightW }
      };
      this.applyZBase(this.host.zBase);
      this.root = typeof hostConfig.root === "string" ? this.documentRef.querySelector(hostConfig.root) : hostConfig.root || this.documentRef.body;
      if (!this.root) throw new Error("\u627E\u4E0D\u5230 CGoWM root \u5BB9\u5668");
      this.root.classList.add("cgowm-host");
      this.workspaceStorageKey = makeWorkspaceStorageKey(this.host.hostId, this.host.programId);
      this.workspaceState = readWorkspaceState(this.storage, this.workspaceStorageKey, {
        widths: this.host.defaultSidebarWidth,
        minSidebarWidth: this.host.minSidebarWidth,
        maxSidebarWidth: this.host.maxSidebarWidth,
        order: this.host.defaultSidebarOrder
      });
      this.mobileWorkspaceStorageKey = makeMobileWorkspaceStorageKey(this.host.hostId, this.host.programId);
      this.mobileWorkspaceState = readMobileWorkspaceState(this.storage, this.mobileWorkspaceStorageKey, {
        activeKey: this.host.mobileDefaultPanel || null,
        detent: this.host.mobileDefaultDetent || "half"
      });
      this.documentRef.addEventListener("keydown", this.boundKeydown);
      this.initialized = true;
      this.bindViewportListeners();
      this.dialogApi = createDialogApi(this);
      this.publicApi = this.createPublicApi();
      const initialVp = viewportOf(this);
      this.lastViewportSize = { width: initialVp.width, height: initialVp.height };
      this.syncSidebars();
      this.syncMobileDock();
      this.emitter.emit("ready", { host: this.host });
      return this.publicApi;
    }
    unbindViewportListeners() {
      while (this.viewportCleanups.length > 0) {
        const fn = this.viewportCleanups.pop();
        try {
          fn();
        } catch {
        }
      }
    }
    bindViewportListeners() {
      this.unbindViewportListeners();
      const win = this.windowRef;
      const doc = this.documentRef;
      win.addEventListener("resize", this.boundResize);
      this.viewportCleanups.push(() => win.removeEventListener("resize", this.boundResize));
      win.addEventListener("orientationchange", this.boundResize);
      this.viewportCleanups.push(() => win.removeEventListener("orientationchange", this.boundResize));
      const orient = win.screen?.orientation;
      if (orient?.addEventListener) {
        orient.addEventListener("change", this.boundResize);
        this.viewportCleanups.push(() => orient.removeEventListener("change", this.boundResize));
      }
      const vv = win.visualViewport;
      if (vv?.addEventListener) {
        vv.addEventListener("resize", this.boundResize);
        this.viewportCleanups.push(() => vv.removeEventListener("resize", this.boundResize));
      }
      const breakpoints = /* @__PURE__ */ new Set([Number(this.host?.mobileBreakpoint) || DEFAULT_MOBILE_BREAKPOINT]);
      const singleMax = Number(this.host?.singleSidebarMaxWidth) || 0;
      if (singleMax > 0) breakpoints.add(singleMax);
      for (const bp of breakpoints) {
        const mql = win.matchMedia?.(`(max-width: ${bp}px)`);
        if (mql?.addEventListener) {
          mql.addEventListener("change", this.boundResize);
          this.viewportCleanups.push(() => mql.removeEventListener("change", this.boundResize));
        } else if (mql?.addListener) {
          mql.addListener(this.boundResize);
          this.viewportCleanups.push(() => mql.removeListener(this.boundResize));
        }
      }
      const docEl = doc?.documentElement;
      if (typeof win.ResizeObserver === "function" && docEl && typeof docEl.addEventListener === "function") {
        const ro = new win.ResizeObserver(() => {
          if (!this.initialized) return;
          const vp = viewportOf(this);
          if (vp.width !== this.lastViewportSize.width || vp.height !== this.lastViewportSize.height) {
            this.handleViewportResize();
          }
        });
        ro.observe(docEl);
        this.viewportCleanups.push(() => ro.disconnect());
      }
    }
    applyZBase(zBase) {
      if (!zBase || typeof zBase !== "object") return;
      for (const [group, baseValue] of Object.entries(zBase)) {
        const numeric = Number(baseValue);
        if (!Number.isFinite(numeric)) continue;
        this.zCounters.set(group, Math.max(numeric, this.zCounters.get(group) || 0));
      }
    }
    configureHost(patch = {}) {
      if (!this.initialized) return this.init(patch);
      if (!patch || typeof patch !== "object") return this.publicApi;
      const rawWidths = patch.defaultSidebarWidth;
      const nextWidths = rawWidths ? {
        left: typeof rawWidths === "object" ? rawWidths.left ?? this.host.defaultSidebarWidth.left : rawWidths,
        right: typeof rawWidths === "object" ? rawWidths.right ?? this.host.defaultSidebarWidth.right : rawWidths
      } : this.host.defaultSidebarWidth;
      const mergedWorkInsets = patch.workAreaInsets ? { ...this.host.workAreaInsets || {}, ...patch.workAreaInsets } : this.host.workAreaInsets;
      const mergedZBase = patch.zBase ? { ...this.host.zBase || {}, ...patch.zBase } : this.host.zBase;
      this.host = {
        ...this.host,
        ...patch,
        defaultSidebarWidth: nextWidths,
        workAreaInsets: mergedWorkInsets,
        zBase: mergedZBase
      };
      this.applyZBase(mergedZBase);
      if (Object.hasOwn(patch, "mobileBreakpoint") || Object.hasOwn(patch, "singleSidebarMaxWidth")) {
        this.bindViewportListeners();
      }
      this.emitter.emit("hostConfigChange", { host: this.host });
      this.handleViewportResize();
      return this.publicApi;
    }
    createPublicApi() {
      return Object.freeze({
        version: "0.1.0",
        register: (config) => this.register(config),
        update: (key, patch) => this.update(key, patch),
        open: (key, options) => this.open(key, options),
        close: (key) => this.close(key),
        destroy: (key) => this.destroy(key),
        minimize: (key) => this.minimize(key),
        restore: (key, options) => this.restore(key, options),
        isMinimized: (key) => this.isMinimized(key),
        setMode: (key, mode, options) => this.setMode(key, mode, options),
        get: (key) => this.get(key),
        list: () => [...this.instances.values()],
        bringToFront: (key) => this.bringToFront(key),
        setMobileDetent: (key, detent) => this.setMobileDetent(key, detent),
        getMobileDetent: (key) => this.getMobileDetent(key),
        on: (event, handler) => this.emitter.on(event, handler),
        off: (event, handler) => this.emitter.off(event, handler),
        destroyAll: () => this.destroyAll(),
        alert: (message, options) => this.dialogApi.alert(message, options),
        confirm: (message, options) => this.dialogApi.confirm(message, options),
        prompt: (message, options) => this.dialogApi.prompt(message, options),
        dialog: (options) => this.dialogApi.dialog(options),
        openRemote: (...args) => this.openRemote(...args),
        getWorkArea: () => this.getWorkArea(),
        getSidebarWidth: (side) => this.getSidebarWidth(side),
        setSidebarWidth: (side, width) => this.setSidebarWidth(side, width),
        isSingleSidebarActive: () => this.isSingleSidebarActive(),
        getSidebarDisplayState: (side) => this.getSidebarDisplayState(side),
        activateSidebar: (side, options) => this.activateSidebar(side, options),
        collapseSidebarToRail: (side) => this.collapseSidebarToRail(side),
        focusSidebarPanel: (key, options) => this.focusSidebarPanel(key, options),
        groupWindows: (targetKey, incomingKey) => this.groupWindows(targetKey, incomingKey),
        ungroupWindow: (key) => this.ungroupWindow(key),
        setActiveTab: (hostKey, tabKey, options) => this.setGroupActiveTab(hostKey, tabKey, options),
        hasPersistedState: (key) => this.hasPersistedState(key),
        isWorkspaceInitialized: () => Boolean(this.workspaceState?.initialized),
        markWorkspaceInitialized: () => this.markWorkspaceInitialized(),
        resetWorkspace: (options) => this.resetWorkspace(options),
        getWorkspaceSnapshot: () => this.getWorkspaceSnapshot(),
        configureHost: (patch) => this.configureHost(patch),
        setMobileDockDucking: (active) => this.setMobileDockDucking(active),
        setActiveMobilePanel: (key, options) => this.setActiveMobilePanel(key, options),
        getMobileWorkspaceState: () => this.mobileWorkspaceState ? { ...this.mobileWorkspaceState } : null,
        addons: this.addons,
        registerAddon: (manifest) => this.addons.registerAddon(manifest),
        registerAddons: (list) => this.addons.registerAddons(list),
        openAddonManager: (options) => this.addons.openAddonManager(options),
        registerCapability: (name, handler) => this.addons.registerCapability(name, handler),
        invokeCapability: (name, payload) => this.addons.invokeCapability(name, payload)
      });
    }
    register(config) {
      if (!this.initialized) throw new Error("\u8BF7\u5148\u8C03\u7528 CGoWM.init()");
      const normalized = normalizeConfig(config, this.host);
      if (this.instances.has(normalized.key)) return this.instances.get(normalized.key);
      try {
        const instance = new CgoWindowInstance(this, normalized);
        this.instances.set(instance.key, instance);
        if (instance.state.mode === "sidebar") {
          this.ensureInSidebarOrder(instance.state.sidebarSide, instance.key);
        }
        const savedDockH = this.workspaceState?.dockHeights?.[instance.key];
        if (savedDockH && instance.state.dockHeight === "auto") {
          instance.state.dockHeight = savedDockH;
        }
        this.emitter.emit("register", { key: instance.key, instance });
        if (config.openOnRegister) instance.open();
        this.syncTabGroups();
        this.syncSidebars();
        this.syncMobileDock();
        return instance;
      } catch (error) {
        this.reportError(error, { phase: "register", key: normalized.key });
        throw error;
      }
    }
    resolve(key) {
      if (key instanceof CgoWindowInstance) return key;
      if (this.instances.has(key)) return this.instances.get(key);
      const matches = [...this.instances.values()].filter((instance) => instance.config.panelId === key);
      return matches.length === 1 ? matches[0] : null;
    }
    get(key) {
      return this.resolve(key) || null;
    }
    open(key, options) {
      return this.resolve(key)?.open(options) || null;
    }
    update(key, patch) {
      return this.resolve(key)?.update(patch) || false;
    }
    close(key) {
      return this.resolve(key)?.close() || false;
    }
    destroy(key) {
      return this.resolve(key)?.destroy() || false;
    }
    minimize(key) {
      return this.resolve(key)?.minimize() || false;
    }
    restore(key, options) {
      return this.resolve(key)?.restore(options) || false;
    }
    isMinimized(key) {
      return this.resolve(key)?.state.lifecycle === "minimized";
    }
    setMode(key, mode, options) {
      return this.resolve(key)?.setMode(mode, options) || false;
    }
    bringToFront(key) {
      const inst = this.resolve(key);
      if (!inst) return false;
      const host = this.getGroupHost(inst.key);
      if (host && host !== inst) {
        this.setGroupActiveTab(host.key, inst.key);
        return host.bringToFront();
      }
      return inst.bringToFront();
    }
    setMobileDetent(key, detent) {
      return this.resolve(key)?.setMobileDetent(detent) || false;
    }
    getMobileDetent(key) {
      return this.resolve(key)?.state.mobileDetent || null;
    }
    destroyAll() {
      for (const instance of [...this.instances.values()]) instance.destroy();
    }
    configureRemote(handler) {
      this.remoteHandler = typeof handler === "function" ? handler : null;
    }
    async openRemote(...args) {
      if (!this.host.remoteEnabled || !this.remoteHandler) return { ok: false, error: "remote_disabled" };
      try {
        return await this.remoteHandler(...args);
      } catch (error) {
        this.reportError(error, { phase: "openRemote", code: "remote_failed" });
        return { ok: false, error: "remote_failed" };
      }
    }
    nextZ(group = "panel") {
      const hostBase = Number(this.host?.zBase?.[group]);
      const base = Number.isFinite(hostBase) ? hostBase : Z_GROUP_BASE[group] ?? Z_GROUP_BASE.panel;
      const current = Math.max(base, this.zCounters.get(group) || base) + 1;
      this.zCounters.set(group, current);
      return current;
    }
    hasPersistedState(key) {
      const targetKey = this.resolve(key)?.key || key;
      return hasWindowState(this.storage, makeStorageKey(this.host.hostId, targetKey));
    }
    markWorkspaceInitialized() {
      if (!this.workspaceState) return;
      this.workspaceState.initialized = true;
      this.persistWorkspace();
    }
    persistWorkspace() {
      if (!this.workspaceState || !this.workspaceStorageKey) return;
      writeWorkspaceState(this.storage, this.workspaceStorageKey, this.workspaceState);
    }
    getWorkspaceSnapshot() {
      if (!this.workspaceState) return null;
      return {
        ...this.workspaceState,
        widths: { ...this.workspaceState.widths },
        order: { left: [...this.workspaceState.order.left], right: [...this.workspaceState.order.right] },
        dockHeights: { ...this.workspaceState.dockHeights },
        groups: this.workspaceState.groups.map((g) => ({ ...g, keys: [...g.keys] })),
        stacks: this.workspaceState.stacks.map((s) => ({ ...s, keys: [...s.keys] }))
      };
    }
    getMobileWorkspaceState() {
      return this.mobileWorkspaceState ? { ...this.mobileWorkspaceState } : null;
    }
    resetWorkspace(options = {}) {
      const preserveAddons = options.preserveAddons !== false;
      const hadExplicitAddons = this.addons?.hasExplicitSavedEnabled;
      this.workspaceState = readWorkspaceState(null, this.workspaceStorageKey, {
        widths: this.host.defaultSidebarWidth,
        minSidebarWidth: this.host.minSidebarWidth,
        maxSidebarWidth: this.host.maxSidebarWidth,
        order: this.host.defaultSidebarOrder
      });
      this.userSelectedMobilePanel = false;
      this.mobileWorkspaceState = readMobileWorkspaceState(null, this.mobileWorkspaceStorageKey, {
        activeKey: this.host.mobileDefaultPanel || null,
        detent: this.host.mobileDefaultDetent || "half"
      });
      clearHostStorage(this.storage, this.host.hostId);
      for (const inst of this.instances.values()) {
        inst.savedLifecycle = null;
      }
      if (preserveAddons && hadExplicitAddons) {
        this.addons.persistEnabledState();
      }
      this.syncTabGroups();
      this.syncSidebars();
      this.syncMobileDock();
      this.emitter.emit("workspaceReset", { hostId: this.host.hostId });
    }
    getWorkArea() {
      const viewport = viewportOf(this);
      const topInset = measureInset(this.documentRef, this.host?.workAreaInsets?.top);
      const bottomInset = measureInset(this.documentRef, this.host?.workAreaInsets?.bottom);
      const top = clamp(topInset, 0, Math.max(0, viewport.height - 64));
      const bottom = clamp(viewport.height - bottomInset, top + 64, viewport.height);
      const isDesktop = viewport.width > this.host.mobileBreakpoint;
      let left = 0;
      let right = viewport.width;
      if (isDesktop) {
        const leftSb = this.sidebars.get("left");
        if (leftSb?.slot && !leftSb.element.hidden && !leftSb.slot.hidden) {
          const lw = Math.round(
            leftSb.slot.getBoundingClientRect().right || leftSb.slot.offsetWidth || Number.parseFloat(leftSb.slot.style.width) || 0
          );
          left = lw;
        }
        const rightSb = this.sidebars.get("right");
        if (rightSb?.slot && !rightSb.element.hidden && !rightSb.slot.hidden) {
          const rw = Math.round(
            rightSb.slot.offsetWidth || Number.parseFloat(rightSb.slot.style.width) || 0
          );
          right = Math.max(left, viewport.width - rw);
        }
      }
      return {
        top,
        bottom,
        left,
        right,
        width: Math.max(0, right - left),
        height: Math.max(0, bottom - top),
        viewportWidth: viewport.width,
        viewportHeight: viewport.height
      };
    }
    getSidebarWidth(side) {
      const safeSide = side === "right" ? "right" : "left";
      return this.workspaceState?.widths?.[safeSide] ?? this.host.defaultSidebarWidth[safeSide];
    }
    setSidebarWidth(side, width) {
      const safeSide = side === "right" ? "right" : "left";
      const viewport = viewportOf(this);
      const maxCap = Math.min(this.host.maxSidebarWidth, Math.max(this.host.minSidebarWidth, Math.floor(viewport.width * 0.45)));
      const nextWidth = Math.round(clamp(width, this.host.minSidebarWidth, maxCap));
      if (this.workspaceState) {
        this.workspaceState.widths[safeSide] = nextWidth;
      }
      const sb = this.sidebars.get(safeSide);
      if (sb) {
        if (sb.slot && !sb.slot.hidden) {
          sb.slot.style.width = `${nextWidth}px`;
        } else if (!sb.slot) {
          sb.element.style.width = `${nextWidth}px`;
        }
        this.root.style.setProperty(`--cwm-sidebar-${safeSide}-width`, `${nextWidth}px`);
      }
      this.emitter.emit("sidebarResize", { side: safeSide, width: nextWidth });
      return nextWidth;
    }
    setDockHeight(key, height) {
      if (!this.workspaceState) return;
      if (height === null || height === "auto") {
        delete this.workspaceState.dockHeights[key];
      } else {
        this.workspaceState.dockHeights[key] = Math.round(Number(height));
      }
      this.persistWorkspace();
    }
    ensureInSidebarOrder(side, key) {
      if (!this.workspaceState) return;
      const safeSide = side === "right" ? "right" : "left";
      const otherSide = safeSide === "left" ? "right" : "left";
      this.workspaceState.order[otherSide] = this.workspaceState.order[otherSide].filter((item) => item !== key);
      if (!this.workspaceState.order[safeSide].includes(key)) {
        this.workspaceState.order[safeSide].push(key);
      }
      this.persistWorkspace();
    }
    removeFromSidebarOrder(side, key) {
      if (!this.workspaceState) return;
      const safeSide = side === "right" ? "right" : "left";
      this.workspaceState.order[safeSide] = this.workspaceState.order[safeSide].filter((item) => item !== key);
      this.persistWorkspace();
    }
    insertInSidebarOrder(side, key, index = -1) {
      if (!this.workspaceState) return;
      const safeSide = side === "right" ? "right" : "left";
      const otherSide = safeSide === "left" ? "right" : "left";
      this.workspaceState.order[otherSide] = this.workspaceState.order[otherSide].filter((item) => item !== key);
      this.workspaceState.order[safeSide] = reorderKeyList(this.workspaceState.order[safeSide], key, index);
      this.persistWorkspace();
    }
    isSingleSidebarActive() {
      if (!this.initialized) return false;
      const maxW = Number(this.host?.singleSidebarMaxWidth) || 0;
      if (maxW <= 0) return false;
      const width = viewportOf(this).width;
      return width > this.host.mobileBreakpoint && width <= maxW;
    }
    getSidebarActiveWindows(side) {
      const safeSide = side === "right" ? "right" : "left";
      const activeWindows = [...this.instances.values()].filter((inst) => {
        if (!["visible", "minimized"].includes(inst.state.lifecycle)) return false;
        if (inst.state.effectiveMode !== "sidebar" || inst.state.sidebarSide !== safeSide) return false;
        const host = this.getGroupHost(inst.key);
        return !host || host === inst;
      });
      const order = this.workspaceState?.order?.[safeSide] || [];
      activeWindows.sort((a, b) => {
        const ia = order.indexOf(a.key);
        const ib = order.indexOf(b.key);
        if (ia === -1 && ib === -1) return 0;
        if (ia === -1) return 1;
        if (ib === -1) return -1;
        return ia - ib;
      });
      return activeWindows;
    }
    getSidebarDisplayState(side) {
      const safeSide = side === "right" ? "right" : "left";
      const sb = this.sidebars.get(safeSide);
      if (!sb || sb.element.hidden) return "hidden";
      return sb.element.dataset.collapsed === "rail" ? "rail" : "expanded";
    }
    activateSidebar(side, { persist = true } = {}) {
      if (!this.workspaceState) return false;
      const safeSide = side === "right" ? "right" : "left";
      const otherSide = safeSide === "left" ? "right" : "left";
      const prevSide = this.workspaceState.activeSidebarSide;
      const prevCollapsed = this.workspaceState.railCollapsed;
      this.workspaceState.activeSidebarSide = safeSide;
      this.workspaceState.railCollapsed = false;
      if (persist) this.persistWorkspace();
      this.hideRailTooltip();
      this.syncSidebars();
      this.emitter.emit("sidebarModeChange", {
        side: safeSide,
        previousSide: prevSide,
        otherSide,
        collapsed: false,
        previousCollapsed: prevCollapsed
      });
      return true;
    }
    collapseSidebarToRail(side) {
      if (!this.workspaceState || !this.isSingleSidebarActive()) return false;
      const safeSide = side === "right" ? "right" : "left";
      const prevCollapsed = this.workspaceState.railCollapsed;
      this.workspaceState.activeSidebarSide = safeSide;
      this.workspaceState.railCollapsed = true;
      this.persistWorkspace();
      this.hideRailTooltip();
      this.syncSidebars();
      this.emitter.emit("sidebarModeChange", {
        side: safeSide,
        collapsed: true,
        previousCollapsed: prevCollapsed
      });
      return true;
    }
    focusSidebarPanel(key, { expandIfMinimized = true, scrollIntoView = true } = {}) {
      const inst = this.resolve(key);
      if (!inst || inst.state.lifecycle === "destroyed") return false;
      const host = this.getGroupHost(inst.key) || inst;
      const side = host.state.sidebarSide === "right" ? "right" : "left";
      if (host.state.mode !== "sidebar") {
        host.setMode("sidebar", { side });
      }
      this.activateSidebar(side, { persist: true });
      if (host !== inst) {
        this.setGroupActiveTab(host.key, inst.key, { scrollIntoView: false });
      }
      if (["hidden", "registered"].includes(host.state.lifecycle)) {
        host.open({ scrollIntoView: false });
      }
      if (expandIfMinimized && host.state.lifecycle === "minimized") {
        host.restore({ scrollIntoView: false });
      } else if (expandIfMinimized && inst.state.lifecycle === "minimized") {
        inst.restore({ scrollIntoView: false });
      }
      host.bringToFront();
      if (scrollIntoView) {
        this.scrollSidebarPanelIntoView(host, { mode: "focus", highlight: true });
      }
      return true;
    }
    triggerRailFlash(targetEl) {
      if (!targetEl) return;
      if (this.railFlashTimer) {
        this.windowRef.clearTimeout?.(this.railFlashTimer);
        this.railFlashTimer = null;
      }
      if (this.railFlashEl && this.railFlashEl !== targetEl) {
        delete this.railFlashEl.dataset.railFlash;
      }
      this.railFlashEl = targetEl;
      delete targetEl.dataset.railFlash;
      void targetEl.offsetWidth;
      targetEl.dataset.railFlash = "true";
      this.railFlashTimer = this.windowRef.setTimeout?.(() => {
        delete targetEl.dataset.railFlash;
        if (this.railFlashEl === targetEl) this.railFlashEl = null;
        this.railFlashTimer = null;
      }, 900);
    }
    waitForScrollFinish(scroller, scrollResult, seq) {
      if (scrollResult && typeof scrollResult.then === "function") {
        return Promise.resolve(scrollResult).then(() => this.sidebarScrollSeq === seq);
      }
      if (!scroller || typeof scroller.addEventListener !== "function") {
        return Promise.resolve(this.sidebarScrollSeq === seq);
      }
      const setTimer = this.windowRef.setTimeout?.bind(this.windowRef) || setTimeout;
      const clearTimer = this.windowRef.clearTimeout?.bind(this.windowRef) || clearTimeout;
      return new Promise((resolve) => {
        let settled = false;
        let timerId = null;
        const finish = () => {
          if (settled) return;
          settled = true;
          if (timerId !== null) clearTimer(timerId);
          scroller.removeEventListener("scrollend", onScrollEnd);
          scroller.removeEventListener("scroll", onScroll);
          resolve(this.sidebarScrollSeq === seq);
        };
        const bumpIdleTimer = () => {
          if (timerId !== null) clearTimer(timerId);
          timerId = setTimer(finish, 120);
        };
        const onScrollEnd = () => finish();
        const onScroll = () => {
          if (this.sidebarScrollSeq !== seq) {
            finish();
            return;
          }
          bumpIdleTimer();
        };
        scroller.addEventListener("scrollend", onScrollEnd, { once: true });
        scroller.addEventListener("scroll", onScroll, { passive: true });
        bumpIdleTimer();
      });
    }
    scrollSidebarPanelIntoView(keyOrInst, { mode = "reveal", highlight = false, animate = true } = {}) {
      const inst = typeof keyOrInst === "string" ? this.resolve(keyOrInst) : keyOrInst;
      if (!inst || inst.state.lifecycle === "destroyed") return false;
      const host = this.getGroupHost(inst.key) || inst;
      if (!host || host.element.hidden || host.state.effectiveMode !== "sidebar" || host.state.lifecycle === "hidden") {
        return false;
      }
      const side = host.state.sidebarSide === "right" ? "right" : "left";
      const sb = this.sidebars.get(side);
      const body = sb?.body;
      if (!sb || !body || body.hidden || sb.element.hidden) return false;
      const bodyRect = body.getBoundingClientRect();
      const hostRect = host.element.getBoundingClientRect();
      const currentTop = Number(body.scrollTop) || 0;
      const viewHeight = body.clientHeight || bodyRect.height || 0;
      const maxScroll = Math.max(0, (body.scrollHeight || 0) - viewHeight);
      if (viewHeight <= 0) return false;
      const itemTop = hostRect.top - bodyRect.top + currentTop;
      const itemHeight = hostRect.height || 0;
      const itemBottom = itemTop + itemHeight;
      const margin = 6;
      let targetTop = currentTop;
      if (mode === "focus") {
        if (itemTop < currentTop + margin || itemBottom > currentTop + viewHeight - margin) {
          targetTop = clamp(Math.round(itemTop - margin), 0, maxScroll);
        }
      } else if (itemTop < currentTop + margin) {
        targetTop = clamp(Math.round(itemTop - margin), 0, maxScroll);
      } else if (itemBottom + margin > currentTop + viewHeight) {
        const neededForBottom = itemBottom + margin - viewHeight;
        const maxTopKeepingHeader = Math.max(0, itemTop - margin);
        targetTop = clamp(Math.round(Math.min(neededForBottom, maxTopKeepingHeader)), 0, maxScroll);
      }
      const seq = ++this.sidebarScrollSeq;
      const reducedMotion = this.windowRef.matchMedia?.("(prefers-reduced-motion: reduce)")?.matches === true;
      const behavior = animate !== false && !reducedMotion ? "smooth" : "auto";
      const needsScroll = Math.abs(targetTop - currentTop) >= 1;
      let scrollResult = null;
      if (needsScroll) {
        if (typeof body.scrollTo === "function") {
          scrollResult = body.scrollTo({ top: targetTop, behavior });
        } else {
          body.scrollTop = targetTop;
        }
      }
      if (highlight) {
        if (needsScroll && behavior === "smooth") {
          this.waitForScrollFinish(body, scrollResult, seq).then((stillLatest) => {
            if (stillLatest && !host.element.hidden && host.state.effectiveMode === "sidebar") {
              this.triggerRailFlash(host.element);
            }
          });
        } else {
          this.triggerRailFlash(host.element);
        }
      }
      return true;
    }
    handleSidebarBodyWheel(event, side) {
      if (!event || event.defaultPrevented || event.ctrlKey) return;
      const rawY = Number(event.deltaY) || 0;
      const rawX = Number(event.deltaX) || 0;
      if (rawY === 0 || Math.abs(rawX) > Math.abs(rawY)) return;
      const sb = this.sidebars.get(side === "right" ? "right" : "left");
      const body = sb?.body;
      if (!sb || !body || body.hidden || (body.scrollHeight || 0) <= (body.clientHeight || 0) + 1) return;
      let deltaPx = rawY;
      if (event.deltaMode === 1) deltaPx *= 16;
      else if (event.deltaMode === 2) deltaPx *= body.clientHeight || 400;
      if (!Number.isFinite(deltaPx) || Math.abs(deltaPx) < 0.1) return;
      let innerScroller = null;
      let node = event.target;
      while (node && node !== body) {
        if (node.nodeType === 1 && (node.scrollHeight || 0) > (node.clientHeight || 0) + 1) {
          let overflowY = node.style?.overflowY || "";
          if (!overflowY && typeof this.windowRef.getComputedStyle === "function") {
            try {
              const computed = this.windowRef.getComputedStyle(node);
              overflowY = computed?.overflowY || computed?.getPropertyValue?.("overflow-y") || "";
            } catch {
              overflowY = "";
            }
          }
          if (/(auto|scroll|overlay)/.test(overflowY) || !overflowY && node.classList?.contains?.("cgowm-content")) {
            innerScroller = node;
            break;
          }
        }
        node = node.parentElement || node.parentNode;
      }
      if (!innerScroller) return;
      const dir = deltaPx > 0 ? 1 : -1;
      const mag = Math.abs(deltaPx);
      const innerMax = Math.max(0, (innerScroller.scrollHeight || 0) - (innerScroller.clientHeight || 0));
      const innerCur = clamp(Number(innerScroller.scrollTop) || 0, 0, innerMax);
      const innerRemain = dir > 0 ? Math.max(0, innerMax - innerCur) : Math.max(0, innerCur);
      if (innerRemain >= mag - 0.5) return;
      const outerMax = Math.max(0, (body.scrollHeight || 0) - (body.clientHeight || 0));
      const outerCur = clamp(Number(body.scrollTop) || 0, 0, outerMax);
      const outerRemain = dir > 0 ? Math.max(0, outerMax - outerCur) : Math.max(0, outerCur);
      if (outerRemain <= 0.5) return;
      if (innerRemain > 0) {
        innerScroller.scrollTop = clamp(innerCur + dir * innerRemain, 0, innerMax);
      }
      const spillover = mag - innerRemain;
      if (spillover > 0) {
        body.scrollTop = clamp(outerCur + dir * spillover, 0, outerMax);
      }
      event.preventDefault?.();
    }
    ensureRailTooltip() {
      if (this.railTooltip?.isConnected) return this.railTooltip;
      const tip = this.documentRef.createElement("div");
      tip.className = "cgowm-rail-tooltip";
      tip.setAttribute("role", "tooltip");
      tip.hidden = true;
      this.root.appendChild(tip);
      this.railTooltip = tip;
      return tip;
    }
    showRailTooltip(targetEl, label, side) {
      if (!targetEl || !label) return;
      const tip = this.ensureRailTooltip();
      tip.textContent = label;
      tip.dataset.side = side === "right" ? "right" : "left";
      tip.hidden = false;
      const rect = targetEl.getBoundingClientRect();
      const viewport = viewportOf(this);
      const centerY = Math.round(rect.top + rect.height / 2);
      tip.style.top = `${clamp(centerY, 24, Math.max(24, viewport.height - 24))}px`;
      if (side === "right") {
        tip.style.left = "";
        tip.style.right = `${Math.max(SIDEBAR_RAIL_WIDTH + 8, Math.round(viewport.width - rect.left + 8))}px`;
      } else {
        tip.style.right = "";
        tip.style.left = `${Math.max(SIDEBAR_RAIL_WIDTH + 8, Math.round(rect.right + 8))}px`;
      }
    }
    hideRailTooltip() {
      if (this.railTooltip) {
        this.railTooltip.hidden = true;
      }
    }
    ensureSidebar(side) {
      const safeSide = side === "right" ? "right" : "left";
      if (this.sidebars.has(safeSide)) return this.sidebars.get(safeSide);
      const doc = this.documentRef;
      const slot = resolveElement(doc, this.host.sidebarTargets?.[safeSide]);
      const element = doc.createElement("aside");
      element.id = `cgowm-sidebar-${safeSide}`;
      element.className = "cgowm-sidebar";
      element.dataset.side = safeSide;
      element.dataset.mount = slot ? "flow" : "fixed";
      element.dataset.collapsed = "false";
      element.setAttribute("aria-label", `${safeSide === "left" ? "\u5DE6\u4FA7" : "\u53F3\u4FA7"}\u7A97\u53E3\u680F`);
      const topbar = doc.createElement("div");
      topbar.className = "cgowm-sidebar-topbar";
      topbar.hidden = true;
      const topbarTitle = doc.createElement("span");
      topbarTitle.className = "cgowm-sidebar-topbar-title";
      topbarTitle.textContent = safeSide === "left" ? "\u5DE5\u5177\u9762\u677F" : "\u52A0\u8F7D\u9879\u680F";
      const topbarActions = doc.createElement("div");
      topbarActions.className = "cgowm-sidebar-topbar-actions";
      const switchBtn = createButton(
        this,
        "cgowm-sidebar-switch-btn",
        safeSide === "left" ? "\u5207\u6362\u81F3\u53F3\u4FA7\u680F" : "\u5207\u6362\u81F3\u5DE6\u4FA7\u680F",
        "reverse",
        13
      );
      switchBtn.addEventListener("click", (event) => {
        event.stopPropagation();
        this.activateSidebar(safeSide === "left" ? "right" : "left", { persist: true });
      });
      const collapseBtn = createButton(
        this,
        "cgowm-sidebar-collapse-btn",
        "\u6536\u8D77\u4E3A\u56FE\u6807\u680F",
        safeSide === "left" ? "chevron-left" : "chevron-right",
        14
      );
      collapseBtn.addEventListener("click", (event) => {
        event.stopPropagation();
        this.collapseSidebarToRail(safeSide);
      });
      topbarActions.append(switchBtn, collapseBtn);
      topbar.append(topbarTitle, topbarActions);
      const body = doc.createElement("div");
      body.className = "cgowm-sidebar-body";
      body.addEventListener("wheel", (event) => this.handleSidebarBodyWheel(event, safeSide), { passive: false });
      const rail = doc.createElement("div");
      rail.className = "cgowm-sidebar-rail";
      rail.dataset.side = safeSide;
      rail.hidden = true;
      const railExpandBtn = createButton(
        this,
        "cgowm-rail-toggle",
        safeSide === "left" ? "\u5C55\u5F00\u5DE6\u4FA7\u5DE5\u5177\u680F" : "\u5C55\u5F00\u53F3\u4FA7\u5DE5\u5177\u680F",
        safeSide === "left" ? "chevron-right" : "chevron-left",
        14
      );
      railExpandBtn.addEventListener("click", (event) => {
        event.stopPropagation();
        this.activateSidebar(safeSide, { persist: true });
      });
      const railItems = doc.createElement("div");
      railItems.className = "cgowm-rail-items";
      railItems.setAttribute("role", "toolbar");
      railItems.setAttribute("aria-label", `${safeSide === "left" ? "\u5DE6\u4FA7" : "\u53F3\u4FA7"}\u5DF2\u6536\u8D77\u9762\u677F\u5FEB\u6377\u56FE\u6807`);
      rail.append(railExpandBtn, railItems);
      element.append(topbar, body, rail);
      let resizer = null;
      if (this.host.sidebarResizable) {
        resizer = doc.createElement("div");
        resizer.className = "cgowm-sidebar-resizer";
        resizer.dataset.side = safeSide;
        resizer.setAttribute("role", "separator");
        resizer.setAttribute("aria-orientation", "vertical");
        resizer.setAttribute("aria-label", `\u8C03\u8282${safeSide === "left" ? "\u5DE6" : "\u53F3"}\u4FA7\u8FB9\u680F\u5BBD\u5EA6`);
        resizer.addEventListener("pointerdown", (event) => this.startSidebarResize(event, safeSide));
        element.appendChild(resizer);
      }
      if (slot) {
        slot.classList.add("cgowm-dock-slot");
        slot.dataset.side = safeSide;
        slot.appendChild(element);
      } else {
        this.root.appendChild(element);
      }
      const result = {
        element,
        topbar,
        switchBtn,
        collapseBtn,
        body,
        rail,
        railExpandBtn,
        railItems,
        slot,
        resizer
      };
      this.sidebars.set(safeSide, result);
      return result;
    }
    startSidebarResize(event, side) {
      if (event.button !== 0) return;
      event.preventDefault();
      event.stopPropagation();
      const sb = this.sidebars.get(side);
      if (!sb) return;
      const startWidth = (sb.slot || sb.element).getBoundingClientRect().width || this.getSidebarWidth(side);
      this.sidebarResizeSession = { side, startX: event.clientX, startWidth };
      this.setAllIframeBlockers(true);
      sb.element.dataset.resizing = "true";
      this.documentRef.body.dataset.cgowmResizingSidebar = side;
      const doc = this.documentRef;
      this.boundSidebarResizeMove = (moveEvent) => {
        const session = this.sidebarResizeSession;
        if (!session) return;
        moveEvent.preventDefault();
        const delta = moveEvent.clientX - session.startX;
        const rawWidth = session.side === "left" ? session.startWidth + delta : session.startWidth - delta;
        this.setSidebarWidth(session.side, rawWidth);
      };
      this.boundSidebarResizeEnd = () => {
        if (!this.sidebarResizeSession) return;
        const doneSide = this.sidebarResizeSession.side;
        doc.removeEventListener("pointermove", this.boundSidebarResizeMove);
        doc.removeEventListener("pointerup", this.boundSidebarResizeEnd);
        doc.removeEventListener("pointercancel", this.boundSidebarResizeEnd);
        this.sidebarResizeSession = null;
        delete sb.element.dataset.resizing;
        delete this.documentRef.body.dataset.cgowmResizingSidebar;
        this.setAllIframeBlockers(false);
        this.persistWorkspace();
        this.emitter.emit("layoutChange", { side: doneSide, width: this.getSidebarWidth(doneSide) });
      };
      doc.addEventListener("pointermove", this.boundSidebarResizeMove, { passive: false });
      doc.addEventListener("pointerup", this.boundSidebarResizeEnd);
      doc.addEventListener("pointercancel", this.boundSidebarResizeEnd);
    }
    renderSidebarRailItems(side, sb, activeWindows) {
      const doc = this.documentRef;
      const buttons = [];
      const appendMemberButton = (member, host) => {
        const isExpanded = host.state.lifecycle === "visible" && (host === member || this.getGroupActiveKey(host.key) === member.key);
        const isUnavailable = Boolean(member.config.unavailable);
        const label = member.config.title || member.config.shortTitle || member.config.panelId;
        const unavailableSuffix = isUnavailable ? `\uFF08${member.config.badge || "\u5F53\u524D\u4E0D\u53EF\u7528"}\uFF09` : "";
        const statusSuffix = isExpanded ? "\uFF08\u5DF2\u5C55\u5F00\uFF0C\u70B9\u51FB\u5207\u6362\u5E76\u6EDA\u52A8\u5B9A\u4F4D\uFF09" : "\uFF08\u5DF2\u6298\u53E0\uFF0C\u70B9\u51FB\u5207\u51FA\u5E76\u5C55\u5F00\uFF09";
        const btn = doc.createElement("button");
        btn.type = "button";
        btn.className = `cgowm-rail-btn${isExpanded ? " is-expanded" : ""}${isUnavailable ? " is-unavailable" : ""}`;
        btn.dataset.cgowmKey = member.key;
        btn.setAttribute("aria-label", `${label}${unavailableSuffix}${statusSuffix}`);
        btn.title = `${label}${unavailableSuffix}`;
        const iconWrap = doc.createElement("span");
        iconWrap.className = "cgowm-rail-btn-icon";
        member.renderIconVisual(iconWrap, member.config.icon || "plugin", 16);
        btn.appendChild(iconWrap);
        btn.addEventListener("mouseenter", () => this.showRailTooltip(btn, `${label}${unavailableSuffix}`, side));
        btn.addEventListener("focus", () => this.showRailTooltip(btn, `${label}${unavailableSuffix}`, side));
        btn.addEventListener("mouseleave", () => this.hideRailTooltip());
        btn.addEventListener("blur", () => this.hideRailTooltip());
        btn.addEventListener("click", (event) => {
          event.stopPropagation();
          this.hideRailTooltip();
          this.focusSidebarPanel(member.key, { expandIfMinimized: true, scrollIntoView: true });
        });
        buttons.push(btn);
      };
      for (const host of activeWindows) {
        const group = this.getGroupForWindow(host.key);
        if (group) {
          const members = group.keys.map((itemKey) => this.get(itemKey)).filter((inst) => inst && ["visible", "minimized"].includes(inst.state.lifecycle));
          if (members.length >= 2) {
            members.forEach((member) => appendMemberButton(member, host));
            continue;
          }
        }
        appendMemberButton(host, host);
      }
      sb.railItems.replaceChildren(...buttons);
    }
    syncSidebars() {
      if (!this.initialized) return;
      const viewport = viewportOf(this);
      const isMobile = viewport.width <= this.host.mobileBreakpoint;
      const singleMode = !isMobile && this.isSingleSidebarActive();
      const sideData = {};
      for (const side of ["left", "right"]) {
        const hasTarget = Boolean(this.host.sidebarTargets?.[side]);
        if (!this.sidebars.has(side) && !hasTarget) {
          sideData[side] = null;
          continue;
        }
        const sb = this.ensureSidebar(side);
        const activeWindows = this.getSidebarActiveWindows(side);
        const orderedElements = activeWindows.map((inst) => inst.element);
        const activeElements = new Set(orderedElements);
        for (const child of [...sb.body.children]) {
          if (child.classList?.contains("cgowm-window") && !activeElements.has(child)) {
            moveElementBefore(this.root, child, null);
          }
        }
        reconcileSidebarWindows(sb.body, orderedElements);
        sideData[side] = { sb, activeWindows };
      }
      const leftCount = sideData.left?.activeWindows.length || 0;
      const rightCount = sideData.right?.activeWindows.length || 0;
      const activeSide = this.workspaceState?.activeSidebarSide === "right" ? "right" : "left";
      const userRailCollapsed = Boolean(this.workspaceState?.railCollapsed);
      const resolvedState = { left: "hidden", right: "hidden" };
      if (!isMobile) {
        if (!singleMode) {
          resolvedState.left = leftCount > 0 ? "expanded" : "hidden";
          resolvedState.right = rightCount > 0 ? "expanded" : "hidden";
        } else {
          if (leftCount > 0 && rightCount > 0) {
            if (userRailCollapsed) {
              resolvedState.left = "rail";
              resolvedState.right = "rail";
            } else {
              resolvedState[activeSide] = "expanded";
              resolvedState[activeSide === "left" ? "right" : "left"] = "rail";
            }
          } else if (leftCount > 0) {
            resolvedState.left = userRailCollapsed && activeSide === "left" ? "rail" : "expanded";
          } else if (rightCount > 0) {
            resolvedState.right = userRailCollapsed && activeSide === "right" ? "rail" : "expanded";
          }
        }
      }
      for (const side of ["left", "right"]) {
        const data = sideData[side];
        if (!data) continue;
        const { sb, activeWindows } = data;
        const otherSide = side === "left" ? "right" : "left";
        const otherCount = otherSide === "left" ? leftCount : rightCount;
        const displayState = resolvedState[side];
        if (displayState === "hidden") {
          sb.element.hidden = true;
          delete sb.element.dataset.collapsed;
          sb.topbar.hidden = true;
          sb.rail.hidden = true;
          sb.body.hidden = false;
          if (sb.resizer) sb.resizer.hidden = true;
          if (sb.slot) {
            sb.slot.hidden = true;
            sb.slot.dataset.empty = "true";
            sb.slot.dataset.collapsed = "false";
            sb.slot.style.width = "";
          }
          this.root.style.removeProperty(`--cwm-sidebar-${side}-width`);
          continue;
        }
        sb.element.hidden = false;
        if (sb.slot) {
          sb.slot.hidden = false;
          sb.slot.dataset.empty = "false";
        }
        if (displayState === "rail") {
          sb.element.dataset.collapsed = "rail";
          if (sb.slot) sb.slot.dataset.collapsed = "rail";
          sb.topbar.hidden = true;
          sb.body.hidden = true;
          sb.rail.hidden = false;
          if (sb.resizer) sb.resizer.hidden = true;
          this.renderSidebarRailItems(side, sb, activeWindows);
          const railW = `${SIDEBAR_RAIL_WIDTH}px`;
          if (sb.slot) {
            sb.slot.style.width = railW;
          } else {
            sb.element.style.width = railW;
          }
          this.root.style.setProperty(`--cwm-sidebar-${side}-width`, railW);
          continue;
        }
        sb.element.dataset.collapsed = "false";
        if (sb.slot) sb.slot.dataset.collapsed = "false";
        sb.body.hidden = false;
        sb.rail.hidden = true;
        sb.topbar.hidden = !singleMode;
        sb.switchBtn.hidden = otherCount === 0;
        if (sb.resizer) sb.resizer.hidden = !this.host.sidebarResizable;
        const baseWidth = this.getSidebarWidth(side);
        const effectiveWidth = singleMode ? Math.min(baseWidth, Math.max(this.host.minSidebarWidth, Math.floor(viewport.width * 0.44))) : baseWidth;
        if (sb.slot) {
          sb.slot.style.width = `${effectiveWidth}px`;
          this.root.style.setProperty(`--cwm-sidebar-${side}-width`, `${effectiveWidth}px`);
        } else if (this.host.sidebarResizable) {
          sb.element.style.width = `${effectiveWidth}px`;
          this.root.style.setProperty(`--cwm-sidebar-${side}-width`, `${effectiveWidth}px`);
        }
      }
      const nextTier = isMobile ? "mobile" : singleMode ? "single-sidebar" : "desktop";
      const prevTier = this.lastViewportTier;
      this.lastViewportTier = nextTier;
      if (this.root?.dataset) {
        this.root.dataset.cgowmViewport = nextTier;
        this.root.dataset.unifiedMobile = this.isUnifiedMobileActive() ? "true" : "false";
      }
      this.documentRef?.documentElement?.setAttribute?.("data-cgowm-mobile", isMobile ? "true" : "false");
      if (isMobile || !sideData.left && !sideData.right) {
        this.hideRailTooltip();
      }
      if (prevTier && prevTier !== nextTier) {
        this.emitter.emit("viewportModeChange", {
          tier: nextTier,
          previousTier: prevTier,
          isMobile,
          singleSidebarMode: singleMode,
          viewport
        });
      }
      this.emitter.emit("layoutChange", {
        sidebars: true,
        singleSidebarMode: singleMode,
        leftState: resolvedState.left,
        rightState: resolvedState.right
      });
    }
    setAllIframeBlockers(blocked) {
      if (blocked) {
        this.documentRef.body?.setAttribute?.("data-cgowm-dragging", "true");
      } else {
        this.documentRef.body?.removeAttribute?.("data-cgowm-dragging");
      }
      for (const inst of this.instances.values()) {
        if (inst.iframeBlocker) inst.iframeBlocker.hidden = !blocked;
      }
    }
    getVisibleFloatingRects(excludeKeys = /* @__PURE__ */ new Set()) {
      const rects = [];
      for (const inst of this.instances.values()) {
        if (excludeKeys.has(inst.key)) continue;
        if (inst.state.effectiveMode !== "float" || inst.element.hidden || ["hidden", "destroyed"].includes(inst.state.lifecycle)) continue;
        const rect = inst.element.getBoundingClientRect();
        if (rect.width > 0 && rect.height > 0) {
          rects.push({ key: inst.key, left: rect.left, top: rect.top, right: rect.right, bottom: rect.bottom, width: rect.width, height: rect.height });
        }
      }
      return rects;
    }
    // ==================== 多标签组合（Tab Group） ====================
    getGroupForWindow(key) {
      return this.workspaceState?.groups?.find((group) => group.keys.includes(key)) || null;
    }
    isWindowGrouped(key) {
      return Boolean(this.getGroupForWindow(key));
    }
    getGroupHost(key) {
      const group = this.getGroupForWindow(key);
      if (!group) return null;
      const members = group.keys.map((itemKey) => this.get(itemKey)).filter((inst) => inst && !["hidden", "destroyed", "registered"].includes(inst.state.lifecycle));
      return members.length >= 2 ? members[0] : null;
    }
    getGroupActiveKey(hostKey) {
      const group = this.getGroupForWindow(hostKey);
      if (!group) return hostKey;
      return group.activeKey;
    }
    groupWindows(targetKey, incomingKey) {
      const target = this.get(targetKey);
      const incoming = this.get(incomingKey);
      if (!target || !incoming || target === incoming) return false;
      if (!target.config.groupable || !incoming.config.groupable) return false;
      if (!this.workspaceState) return false;
      const targetHost = this.getGroupHost(target.key) || target;
      const desiredMode = targetHost.state.mode;
      const desiredSide = targetHost.state.sidebarSide;
      this.detachWindowFromStack(incoming.key, { sync: false });
      this.workspaceState.groups = mergeWindowIntoGroup(
        this.workspaceState.groups,
        targetHost.key,
        incoming.key,
        () => `group-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`
      );
      if (incoming.state.mode !== desiredMode || incoming.state.sidebarSide !== desiredSide) {
        incoming.state.mode = desiredMode;
        incoming.state.sidebarSide = desiredSide;
        if (desiredMode === "sidebar") this.ensureInSidebarOrder(desiredSide, incoming.key);
        else this.removeFromSidebarOrder(incoming.state.sidebarSide, incoming.key);
        incoming.applyResponsiveMode();
      }
      if (targetHost.state.lifecycle === "minimized") {
        targetHost.restore();
      }
      this.syncTabGroups();
      this.syncSidebars();
      this.reflowStacks();
      this.persistWorkspace();
      targetHost.persist();
      incoming.persist();
      targetHost.bringToFront();
      this.emitter.emit("groupChange", { groups: this.workspaceState.groups });
      return true;
    }
    ungroupWindow(key) {
      return this.removeWindowFromGroup(key, { sync: true });
    }
    removeWindowFromGroup(key, { sync = true } = {}) {
      if (!this.workspaceState) return false;
      const had = this.isWindowGrouped(key);
      if (!had) return false;
      this.workspaceState.groups = removeWindowFromGroups(this.workspaceState.groups, key);
      if (sync) {
        this.syncTabGroups();
        this.syncSidebars();
        this.persistWorkspace();
        this.emitter.emit("groupChange", { groups: this.workspaceState.groups });
      }
      return true;
    }
    detachTabWindow(tabKey, clientX, clientY) {
      const inst = this.get(tabKey);
      if (!inst) return null;
      const host = this.getGroupHost(tabKey);
      const hostRect = host?.element.getBoundingClientRect();
      this.removeWindowFromGroup(tabKey, { sync: false });
      const workArea = this.getWorkArea();
      const width = inst.state.width || inst.config.defaultWidth;
      inst.state.mode = "float";
      inst.state.lifecycle = "visible";
      inst.state.x = clamp(Math.round(clientX - width / 2), 0, Math.max(0, workArea.viewportWidth - width));
      inst.state.y = clamp(Math.round(clientY - 14), workArea.top, Math.max(workArea.top, workArea.bottom - 48));
      if (hostRect && hostRect.width >= inst.config.minWidth && host?.state.effectiveMode === "float") {
        inst.state.width = Math.round(hostRect.width);
      }
      inst.element.hidden = false;
      inst.element.classList.remove("cgowm-minimized");
      inst.contentElement.hidden = false;
      this.restoreOwnContentShell(inst);
      inst.applyResponsiveMode();
      this.syncTabGroups();
      this.syncSidebars();
      this.persistWorkspace();
      inst.persist();
      this.emitter.emit("groupChange", { groups: this.workspaceState.groups });
      return inst;
    }
    setGroupActiveTab(hostKey, tabKey, options = {}) {
      const group = this.getGroupForWindow(hostKey) || this.getGroupForWindow(tabKey);
      if (!group || !group.keys.includes(tabKey)) return false;
      group.activeKey = tabKey;
      this.syncTabGroups();
      this.reflowStacks();
      this.persistWorkspace();
      this.emitter.emit("tabChange", { groupId: group.id, activeKey: tabKey });
      if (options.scrollIntoView !== false) {
        const host = this.getGroupHost(hostKey) || this.get(hostKey);
        if (host?.state.effectiveMode === "sidebar" && host.state.lifecycle === "visible") {
          this.scrollSidebarPanelIntoView(host, { mode: "reveal" });
        }
      }
      return true;
    }
    moveGroupMembersMode(hostKey, mode, side) {
      const group = this.getGroupForWindow(hostKey);
      if (!group) return;
      for (const memberKey of group.keys) {
        if (memberKey === hostKey) continue;
        const member = this.get(memberKey);
        if (!member) continue;
        const prevSide = member.state.sidebarSide;
        member.state.mode = mode;
        if (side === "left" || side === "right") member.state.sidebarSide = side;
        if (mode === "sidebar") {
          this.ensureInSidebarOrder(member.state.sidebarSide, member.key);
          if (prevSide && prevSide !== member.state.sidebarSide) {
            this.removeFromSidebarOrder(prevSide, member.key);
          }
        } else {
          this.removeFromSidebarOrder(prevSide, member.key);
        }
        member.applyResponsiveMode();
        member.persist();
      }
    }
    restoreOwnContentShell(inst) {
      if (!inst || inst.state.lifecycle === "destroyed") return;
      if (this.mobileDock?.hostedKey === inst.key && this.isUnifiedMobileActive()) return;
      const firstResizer = inst.element.querySelector(":scope > .cgowm-resizer");
      if (inst.contentElement.parentNode !== inst.element) {
        moveElementBefore(inst.element, inst.contentElement, firstResizer);
      }
      delete inst.element.dataset.grouped;
      delete inst.element.dataset.groupedHost;
      inst.dragHandle.hidden = false;
      inst.tabstrip.hidden = true;
      if (inst.tabstrip.childNodes.length > 0) inst.tabstrip.replaceChildren();
      inst.contentElement.hidden = inst.state.lifecycle === "minimized" && inst.resolveMinimizeMode() === "collapse";
      if (!["hidden", "destroyed", "registered"].includes(inst.state.lifecycle) && inst.state.effectiveMode !== "none") {
        inst.element.hidden = false;
      }
    }
    syncTabGroups() {
      if (!this.workspaceState || this.isUnifiedMobileActive()) return;
      const activeHostedContentOwners = /* @__PURE__ */ new Set();
      for (const group of this.workspaceState.groups) {
        const members = group.keys.map((key) => this.get(key)).filter((inst) => inst && !["hidden", "destroyed", "registered"].includes(inst.state.lifecycle));
        if (members.length < 2) continue;
        const host = members[0];
        if (!members.some((m) => m.key === group.activeKey)) {
          group.activeKey = host.key;
        }
        const collapsed = host.state.lifecycle === "minimized";
        host.element.dataset.grouped = "true";
        delete host.element.dataset.groupedHost;
        if (host.state.effectiveMode !== "none") host.element.hidden = false;
        host.dragHandle.hidden = true;
        host.tabstrip.hidden = false;
        const doc = this.documentRef;
        const tabs = [];
        const firstResizer = host.element.querySelector(":scope > .cgowm-resizer");
        for (const member of members) {
          activeHostedContentOwners.add(member.key);
          const isActive = member.key === group.activeKey;
          if (member !== host) {
            member.element.hidden = true;
            member.element.dataset.groupedHost = host.key;
            delete member.element.dataset.grouped;
          }
          if (member.contentElement.parentNode !== host.element) {
            moveElementBefore(host.element, member.contentElement, firstResizer);
          }
          member.contentElement.hidden = collapsed || !isActive;
          const tab = doc.createElement("button");
          tab.type = "button";
          const isUnavailable = Boolean(member.config.unavailable);
          tab.className = `cgowm-tab${isActive ? " is-active" : ""}${isUnavailable ? " is-unavailable" : ""}`;
          tab.dataset.tabKey = member.key;
          tab.setAttribute("role", "tab");
          tab.setAttribute("aria-selected", isActive ? "true" : "false");
          const baseTitle = member.config.title || member.config.panelId;
          tab.title = isUnavailable && member.config.badge ? `${baseTitle}\uFF08${member.config.badge}\uFF09` : baseTitle;
          if (member.config.icon) {
            const iconSpan = doc.createElement("span");
            iconSpan.className = "cgowm-tab-icon";
            member.renderIconVisual(iconSpan, member.config.icon, 13);
            if (!iconSpan.hidden) tab.appendChild(iconSpan);
          }
          const label = doc.createElement("span");
          label.className = "cgowm-tab-label";
          label.textContent = member.config.shortTitle || member.config.title || member.config.panelId;
          tab.appendChild(label);
          if (member.config.showClose) {
            const closeIcon = doc.createElement("span");
            closeIcon.className = "cgowm-tab-close";
            closeIcon.setAttribute("role", "button");
            closeIcon.setAttribute("aria-label", `\u5173\u95ED ${label.textContent}`);
            renderCgoIcon(this, closeIcon, "close", 11);
            closeIcon.hidden = false;
            tab.appendChild(closeIcon);
          }
          tabs.push(tab);
        }
        host.tabstrip.replaceChildren(...tabs);
      }
      for (const inst of this.instances.values()) {
        if (!activeHostedContentOwners.has(inst.key)) {
          this.restoreOwnContentShell(inst);
        }
      }
    }
    // ==================== 纵向串联吸附栈（Floating Stack） ====================
    getStackForWindow(key) {
      return this.workspaceState?.stacks?.find((stack) => stack.keys.includes(key)) || null;
    }
    attachWindowToStack(topKey, bottomKey) {
      const topInst = this.get(topKey);
      const bottomInst = this.get(bottomKey);
      if (!topInst || !bottomInst || !this.workspaceState) return false;
      if (!topInst.config.groupable || !bottomInst.config.groupable) return false;
      this.workspaceState.stacks = attachWindowToStack(
        this.workspaceState.stacks,
        topKey,
        bottomKey,
        () => `stack-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`
      );
      bottomInst.state.x = topInst.state.x;
      bottomInst.state.width = topInst.state.width;
      bottomInst.applyGeometry();
      this.reflowStacks();
      this.persistWorkspace();
      this.emitter.emit("stackChange", { stacks: this.workspaceState.stacks });
      return true;
    }
    detachWindowFromStack(key, { sync = true } = {}) {
      if (!this.workspaceState) return false;
      const had = Boolean(this.getStackForWindow(key));
      if (!had) return false;
      this.workspaceState.stacks = detachWindowFromStacks(this.workspaceState.stacks, key);
      if (sync) {
        this.reflowStacks();
        this.persistWorkspace();
        this.emitter.emit("stackChange", { stacks: this.workspaceState.stacks });
      }
      return true;
    }
    reflowStacks() {
      if (!this.workspaceState) return;
      for (const stack of this.workspaceState.stacks) {
        const members = stack.keys.map((key) => this.get(key)).filter((inst) => inst && inst.state.effectiveMode === "float" && !inst.element.hidden && !["hidden", "destroyed"].includes(inst.state.lifecycle));
        if (members.length < 2) continue;
        let cursorY = members[0].state.y + members[0].element.getBoundingClientRect().height;
        const baseX = members[0].state.x;
        const baseW = members[0].state.width;
        for (let i = 1; i < members.length; i += 1) {
          const inst = members[i];
          inst.state.x = baseX;
          inst.state.y = Math.round(cursorY);
          inst.state.width = baseW;
          inst.applyGeometry();
          cursorY = inst.state.y + inst.element.getBoundingClientRect().height;
        }
      }
    }
    // ==================== 拖拽热区、插入线与组合提示 ====================
    detectSidebarDropZone(clientX, clientY, draggingInstance) {
      if (!draggingInstance?.config.allowModes.includes("sidebar")) return null;
      const viewport = viewportOf(this);
      if (viewport.width <= this.host.mobileBreakpoint) return null;
      const hotZone = Math.max(this.host.hotZone ?? DEFAULT_HOT_ZONE, 28);
      const leftSb = this.sidebars.get("left");
      const leftVisible = Boolean(leftSb && !leftSb.element.hidden);
      const leftRect = leftVisible ? leftSb.element.getBoundingClientRect() : null;
      if (leftVisible && leftRect && clientX <= leftRect.right) {
        const insertIndex = this.computeSidebarInsertIndex("left", clientY, draggingInstance.key);
        return { side: "left", insertIndex, rect: leftRect };
      }
      if (!leftVisible && clientX <= hotZone) {
        return { side: "left", insertIndex: -1, rect: null };
      }
      const rightSb = this.sidebars.get("right");
      const rightVisible = Boolean(rightSb && !rightSb.element.hidden);
      const rightRect = rightVisible ? rightSb.element.getBoundingClientRect() : null;
      if (rightVisible && rightRect && clientX >= rightRect.left) {
        const insertIndex = this.computeSidebarInsertIndex("right", clientY, draggingInstance.key);
        return { side: "right", insertIndex, rect: rightRect };
      }
      if (!rightVisible && clientX >= viewport.width - hotZone) {
        return { side: "right", insertIndex: -1, rect: null };
      }
      return null;
    }
    computeSidebarInsertIndex(side, clientY, excludeKey) {
      const sb = this.sidebars.get(side);
      if (!sb) return -1;
      if (sb.element.dataset.collapsed === "rail") {
        const items = [...sb.railItems.querySelectorAll(".cgowm-rail-btn")].filter((el) => el.dataset.cgowmKey !== excludeKey);
        for (let i = 0; i < items.length; i += 1) {
          const rect = items[i].getBoundingClientRect();
          if (clientY < rect.top + rect.height / 2) {
            return i;
          }
        }
        return items.length;
      }
      const children = [...sb.body.querySelectorAll(":scope > .cgowm-window")].filter((el) => el.dataset.cgowmKey !== excludeKey && !el.hidden);
      for (let i = 0; i < children.length; i += 1) {
        const rect = children[i].getBoundingClientRect();
        if (clientY < rect.top + rect.height / 2) {
          return i;
        }
      }
      return children.length;
    }
    findSidebarDropTarget(draggingInstance, side, clientX, clientY) {
      const sb = this.sidebars.get(side);
      if (!sb) return { groupTargetKey: null, insertIndex: -1 };
      const children = [...sb.body.querySelectorAll(":scope > .cgowm-window")].filter((el) => el.dataset.cgowmKey !== draggingInstance.key && !el.hidden);
      if (draggingInstance.config.groupable) {
        for (const el of children) {
          const target = this.get(el.dataset.cgowmKey);
          if (!target || !target.config.groupable) continue;
          const titleRect = target.titlebar.getBoundingClientRect();
          if (clientX >= titleRect.left + 8 && clientX <= titleRect.right - 8 && clientY >= titleRect.top + 4 && clientY <= titleRect.bottom - 4) {
            target.element.dataset.groupDrop = "tab";
            this.hideSidebarDropIndicator();
            return { groupTargetKey: target.key, insertIndex: -1 };
          }
        }
      }
      const insertIndex = this.computeSidebarInsertIndex(side, clientY, draggingInstance.key);
      this.showSidebarDropIndicator(sb, children, insertIndex);
      return { groupTargetKey: null, insertIndex };
    }
    showSidebarDropIndicator(sb, children, insertIndex) {
      if (!this.sidebarDropIndicator) {
        this.sidebarDropIndicator = this.documentRef.createElement("div");
        this.sidebarDropIndicator.className = "cgowm-dock-drop-indicator";
      }
      const indicator = this.sidebarDropIndicator;
      indicator.hidden = false;
      if (insertIndex >= 0 && insertIndex < children.length) {
        sb.body.insertBefore(indicator, children[insertIndex]);
      } else {
        sb.body.appendChild(indicator);
      }
    }
    hideSidebarDropIndicator() {
      if (this.sidebarDropIndicator) {
        this.sidebarDropIndicator.hidden = true;
        this.sidebarDropIndicator.remove();
      }
    }
    updateFloatingDropTargets(draggingInstance, clientX, clientY, excludeKeys = /* @__PURE__ */ new Set()) {
      this.clearDropTargets();
      if (!draggingInstance.config.groupable) return { groupTargetKey: null, stackTargetKey: null };
      const candidates = [...this.instances.values()].filter((inst) => !excludeKeys.has(inst.key) && inst.config.groupable && !inst.element.hidden && ["visible", "minimized"].includes(inst.state.lifecycle) && ["float", "sidebar"].includes(inst.state.effectiveMode));
      for (const target of candidates) {
        const titleRect = target.titlebar.getBoundingClientRect();
        if (clientX >= titleRect.left && clientX <= titleRect.right && clientY >= titleRect.top - 4 && clientY <= titleRect.bottom + 4) {
          target.element.dataset.groupDrop = "tab";
          return { groupTargetKey: target.key, stackTargetKey: null };
        }
      }
      if (draggingInstance.state.effectiveMode === "float") {
        const dragRect = draggingInstance.element.getBoundingClientRect();
        const threshold = this.host.snapThreshold ?? DEFAULT_SNAP_THRESHOLD;
        for (const target of candidates) {
          if (target.state.effectiveMode !== "float") continue;
          const targetRect = target.element.getBoundingClientRect();
          const overlapX = Math.min(dragRect.right, targetRect.right) - Math.max(dragRect.left, targetRect.left);
          const minW = Math.min(dragRect.width, targetRect.width);
          if (overlapX >= minW * 0.45 && Math.abs(dragRect.top - targetRect.bottom) <= threshold) {
            target.element.dataset.groupDrop = "stack";
            return { groupTargetKey: null, stackTargetKey: target.key };
          }
        }
      }
      return { groupTargetKey: null, stackTargetKey: null };
    }
    clearDropTargets() {
      for (const inst of this.instances.values()) {
        delete inst.element.dataset.groupDrop;
      }
    }
    updateHotZonePreview(clientX, clientY, instance) {
      const drop = this.detectSidebarDropZone(clientX, clientY, instance);
      if (!drop) {
        this.hideHotZonePreview();
        return null;
      }
      if (!this.hotZonePreview) {
        this.hotZonePreview = this.documentRef.createElement("div");
        this.hotZonePreview.className = "cgowm-hot-zone-preview";
        this.root.appendChild(this.hotZonePreview);
      }
      const workArea = this.getWorkArea();
      this.hotZonePreview.dataset.side = drop.side;
      this.hotZonePreview.style.top = `${workArea.top}px`;
      this.hotZonePreview.style.bottom = `${Math.max(0, workArea.viewportHeight - workArea.bottom)}px`;
      if (drop.rect) {
        const sb = this.sidebars.get(drop.side);
        const isRail = sb?.element.dataset.collapsed === "rail";
        if (isRail) {
          this.hotZonePreview.style.width = `${Math.round(this.getSidebarWidth(drop.side))}px`;
          this.hideSidebarDropIndicator();
        } else {
          this.hotZonePreview.style.width = `${Math.round(drop.rect.width)}px`;
          if (sb) {
            const children = [...sb.body.querySelectorAll(":scope > .cgowm-window")].filter((el) => !el.hidden);
            this.showSidebarDropIndicator(sb, children, drop.insertIndex);
          }
        }
      } else {
        this.hotZonePreview.style.width = "";
        this.hideSidebarDropIndicator();
      }
      this.hotZonePreview.hidden = false;
      return drop;
    }
    hideHotZonePreview() {
      if (this.hotZonePreview) this.hotZonePreview.hidden = true;
      this.hideSidebarDropIndicator();
    }
    // ==================== 移动端统一单底栏抽屉（Scheme A） ====================
    isUnifiedMobileActive() {
      if (!this.initialized || this.host?.mobileWorkspace !== "unified-sheet") return false;
      return viewportOf(this).width <= (this.host?.mobileBreakpoint ?? DEFAULT_MOBILE_BREAKPOINT);
    }
    isUnifiedMobileEligible(instance) {
      if (!instance || instance.state.lifecycle === "destroyed") return false;
      if (instance.config.desktopPresentation) return false;
      if (instance.config.mobileMode !== "sheet") return false;
      if (["dialog", "alertdialog"].includes(instance.config.role)) return false;
      return true;
    }
    getMobileDockCandidates() {
      const primary = [];
      const addon = [];
      for (const inst of this.instances.values()) {
        if (!this.isUnifiedMobileEligible(inst)) continue;
        if (!inst.config.mobileAlwaysAvailable && !["visible", "minimized"].includes(inst.state.lifecycle)) {
          continue;
        }
        if (inst.config.mobileGroup === "addon") addon.push(inst);
        else primary.push(inst);
      }
      const order = this.host?.defaultSidebarOrder?.left || [];
      if (order.length > 0) {
        primary.sort((a, b) => {
          const ia = order.indexOf(a.key);
          const ib = order.indexOf(b.key);
          if (ia === -1 && ib === -1) return 0;
          if (ia === -1) return 1;
          if (ib === -1) return -1;
          return ia - ib;
        });
      }
      return [...primary, ...addon];
    }
    ensureMobileDock() {
      if (this.mobileDock?.element?.isConnected) return this.mobileDock;
      const doc = this.documentRef;
      const element = doc.createElement("section");
      element.className = "cgowm-window cgowm-mobile-dock";
      element.dataset.mode = "sheet";
      element.setAttribute("role", "region");
      element.setAttribute("aria-label", "\u79FB\u52A8\u7AEF\u5DE5\u5177\u62BD\u5C49");
      element.hidden = true;
      const grabberZone = doc.createElement("div");
      grabberZone.className = "cgowm-mobile-grabber-zone cgowm-titlebar-drag-handle";
      const grabber = doc.createElement("div");
      grabber.className = "cgowm-grabber";
      grabber.setAttribute("aria-hidden", "true");
      grabberZone.appendChild(grabber);
      const bar = doc.createElement("header");
      bar.className = "cgowm-titlebar cgowm-mobile-dock-bar";
      const pillbar = doc.createElement("div");
      pillbar.className = "cgowm-mobile-pillbar";
      pillbar.setAttribute("role", "tablist");
      pillbar.setAttribute("aria-label", "\u5DE5\u5177\u4E0E\u52A0\u8F7D\u9879\u5207\u6362");
      const actionBtn = doc.createElement("button");
      actionBtn.type = "button";
      actionBtn.className = "cgowm-control cgowm-mobile-action-btn";
      actionBtn.hidden = true;
      bar.append(pillbar, actionBtn);
      const body = doc.createElement("div");
      body.className = "cgowm-content cgowm-mobile-dock-body";
      element.append(grabberZone, bar, body);
      this.root.appendChild(element);
      const dockState = {
        key: "__mobile_dock__",
        manager: this,
        element,
        grabberZone,
        bar,
        pillbar,
        actionBtn,
        actionKey: null,
        lastPillKey: null,
        body,
        hostedKey: null,
        ducking: false,
        controller: null,
        connected: false,
        config: {
          mobileDetents: ["collapsed", "half", "full"],
          mobileResizable: true,
          mobileFooterHeight: this.host?.mobileFooterHeight
        },
        state: {
          mobileDetent: this.mobileWorkspaceState?.detent || this.host?.mobileDefaultDetent || "half"
        },
        setMobileDetent: (detent) => this.setMobileDockDetent(detent)
      };
      actionBtn.addEventListener("click", (event) => {
        event.stopPropagation();
        this.handleMobileActionClick();
      });
      dockState.controller = new SheetController(dockState);
      this.mobileDock = dockState;
      return dockState;
    }
    persistMobileWorkspaceState() {
      if (!this.mobileWorkspaceState || !this.mobileWorkspaceStorageKey) return;
      writeMobileWorkspaceState(this.storage, this.mobileWorkspaceStorageKey, this.mobileWorkspaceState);
    }
    setMobileDockDetent(detent, { animate = true } = {}) {
      if (!["collapsed", "half", "full"].includes(detent)) return false;
      const dock = this.mobileDock;
      const prev = this.mobileWorkspaceState?.detent || "half";
      if (this.mobileWorkspaceState) {
        this.mobileWorkspaceState.detent = detent;
        this.persistMobileWorkspaceState();
      }
      if (dock) {
        dock.state.mobileDetent = detent;
        dock.element.dataset.detent = detent;
        dock.ducking = false;
        delete dock.element.dataset.ducking;
        dock.controller?.recalculate?.();
        dock.controller?.apply?.(detent, animate);
      }
      if (prev !== detent) {
        this.emitter.emit("detentChange", { key: "__mobile_dock__", detent, previousDetent: prev, dragging: false });
      }
      return true;
    }
    setActiveMobilePanel(key, { expandIfCollapsed = true, persist = true } = {}) {
      const target = this.resolve(key);
      if (!target || !this.mobileWorkspaceState) return false;
      this.userSelectedMobilePanel = true;
      this.mobileWorkspaceState.activeKey = target.key;
      if (target.config.mobileSlot !== "action" && this.mobileDock) {
        this.mobileDock.lastPillKey = target.key;
      }
      if (expandIfCollapsed && this.mobileWorkspaceState.detent === "collapsed") {
        this.mobileWorkspaceState.detent = "half";
        if (this.mobileDock) this.mobileDock.state.mobileDetent = "half";
      }
      if (persist) this.persistMobileWorkspaceState();
      this.syncMobileDock();
      return true;
    }
    handleMobilePillClick(key) {
      const prevDetent = this.mobileDock?.state.mobileDetent || this.mobileWorkspaceState?.detent || "half";
      this.setActiveMobilePanel(key, { expandIfCollapsed: true, persist: true });
      if (prevDetent === "collapsed" && this.mobileDock && !this.mobileDock.ducking) {
        this.mobileDock.controller?.apply?.(this.mobileDock.state.mobileDetent, true);
      }
    }
    handleMobileActionClick() {
      const dock = this.mobileDock;
      const actionKey = dock?.actionKey;
      if (!actionKey) return;
      const prevDetent = dock.state.mobileDetent || this.mobileWorkspaceState?.detent || "half";
      const curActive = dock.hostedKey || this.mobileWorkspaceState?.activeKey;
      if (curActive === actionKey && prevDetent !== "collapsed") {
        const candidates = this.getMobileDockCandidates().filter((inst) => inst.config.mobileSlot !== "action");
        const fallback = candidates.find((inst) => inst.key === dock.lastPillKey) || candidates.find((inst) => inst.key === this.host?.mobileDefaultPanel) || candidates[0];
        if (fallback) {
          this.setActiveMobilePanel(fallback.key, { expandIfCollapsed: true, persist: true });
        }
        return;
      }
      if (curActive && curActive !== actionKey) {
        dock.lastPillKey = curActive;
      }
      this.setActiveMobilePanel(actionKey, { expandIfCollapsed: true, persist: true });
      if (prevDetent === "collapsed" && !dock.ducking) {
        dock.controller?.apply?.(dock.state.mobileDetent, true);
      }
    }
    releaseMobileDockHostedContent() {
      const dock = this.mobileDock;
      if (!dock?.hostedKey) return;
      const prev = this.get(dock.hostedKey);
      dock.hostedKey = null;
      if (!prev || prev.state.lifecycle === "destroyed") return;
      const firstResizer = prev.element.querySelector(":scope > .cgowm-resizer");
      if (prev.contentElement.parentNode !== prev.element) {
        moveElementBefore(prev.element, prev.contentElement, firstResizer);
      }
    }
    teardownMobileDock() {
      const dock = this.mobileDock;
      if (!dock) return;
      this.releaseMobileDockHostedContent();
      dock.ducking = false;
      delete dock.element.dataset.ducking;
      if (dock.connected) {
        dock.controller?.disconnect();
        dock.connected = false;
      }
      dock.element.hidden = true;
    }
    setMobileDockDucking(active) {
      const dock = this.mobileDock;
      if (!this.isUnifiedMobileActive() || !dock || dock.element.hidden) {
        if (dock) {
          dock.ducking = false;
          delete dock.element.dataset.ducking;
        }
        return false;
      }
      if (active) {
        dock.ducking = true;
        dock.element.dataset.ducking = "true";
        dock.controller?.recalculate?.();
        dock.controller?.apply?.("collapsed", true);
      } else if (dock.ducking) {
        dock.ducking = false;
        delete dock.element.dataset.ducking;
        dock.controller?.recalculate?.();
        dock.controller?.apply?.(dock.state.mobileDetent || "half", true);
      }
      return true;
    }
    syncMobileDock() {
      if (!this.initialized) return;
      if (!this.isUnifiedMobileActive()) {
        this.teardownMobileDock();
        return;
      }
      const candidates = this.getMobileDockCandidates();
      if (candidates.length === 0) {
        this.teardownMobileDock();
        return;
      }
      const dock = this.ensureMobileDock();
      dock.element.hidden = false;
      dock.state.mobileDetent = this.mobileWorkspaceState?.detent || dock.state.mobileDetent || "half";
      dock.element.dataset.detent = dock.state.mobileDetent;
      const minZ = (Number(this.host?.zBase?.panel) || Z_GROUP_BASE.panel) + 20;
      if ((Number.parseInt(dock.element.style.zIndex, 10) || 0) < minZ) {
        dock.element.style.zIndex = String(Math.max(minZ, this.nextZ("panel")));
      }
      const actionInst = candidates.find((inst) => inst.config.mobileSlot === "action") || null;
      const pillCandidates = actionInst ? candidates.filter((inst) => inst !== actionInst) : candidates;
      const availablePillCandidates = pillCandidates.filter((inst) => !inst.config.unavailable);
      const defaultActiveInst = availablePillCandidates.find((inst) => inst.key === this.host?.mobileDefaultPanel) || availablePillCandidates[0] || pillCandidates.find((inst) => inst.key === this.host?.mobileDefaultPanel) || pillCandidates[0] || candidates[0];
      let savedActive = candidates.find((inst) => inst.key === this.mobileWorkspaceState?.activeKey) || null;
      if (!this.userSelectedMobilePanel && savedActive && savedActive === actionInst && pillCandidates.length > 0) {
        savedActive = null;
      }
      if (!this.userSelectedMobilePanel && savedActive?.config?.unavailable && availablePillCandidates.length > 0) {
        savedActive = null;
      }
      const activeInst = savedActive || defaultActiveInst;
      if (activeInst !== actionInst) {
        dock.lastPillKey = activeInst.key;
      }
      if (this.mobileWorkspaceState && this.mobileWorkspaceState.activeKey !== activeInst.key && (this.userSelectedMobilePanel || activeInst.key === this.host?.mobileDefaultPanel || !this.host?.mobileDefaultPanel && activeInst !== actionInst)) {
        this.mobileWorkspaceState.activeKey = activeInst.key;
        this.persistMobileWorkspaceState();
      }
      const prevHosted = dock.hostedKey;
      if (prevHosted !== activeInst.key || activeInst.contentElement.parentNode !== dock.body) {
        this.releaseMobileDockHostedContent();
        moveElementBefore(dock.body, activeInst.contentElement, null);
        activeInst.contentElement.hidden = false;
        dock.hostedKey = activeInst.key;
        if (prevHosted !== activeInst.key) {
          this.emitter.emit("mobileTabChange", { key: activeInst.key, previousKey: prevHosted, instance: activeInst });
        }
      }
      const doc = this.documentRef;
      const pillNodes = [];
      let insertedDivider = false;
      for (const inst of pillCandidates) {
        const isAddon = inst.config.mobileGroup === "addon";
        if (isAddon && !insertedDivider && pillNodes.length > 0) {
          const div = doc.createElement("span");
          div.className = "cgowm-mobile-pill-divider";
          div.setAttribute("aria-hidden", "true");
          pillNodes.push(div);
          insertedDivider = true;
        }
        const isActive = inst.key === activeInst.key;
        const isUnavailable = Boolean(inst.config.unavailable);
        const pill = doc.createElement("button");
        pill.type = "button";
        pill.className = `cgowm-mobile-pill${isActive ? " is-active" : ""}${isAddon ? " is-addon" : ""}${isUnavailable ? " is-unavailable" : ""}`;
        pill.dataset.cgowmKey = inst.key;
        pill.setAttribute("role", "tab");
        pill.setAttribute("aria-selected", isActive ? "true" : "false");
        const pillLabelText = inst.config.title || inst.config.shortTitle || inst.config.panelId;
        pill.title = isUnavailable ? `${pillLabelText}\uFF08${inst.config.badge || "\u5F53\u524D\u4E0D\u53EF\u7528"}\uFF09` : pillLabelText;
        if (inst.config.icon) {
          const iconSpan = doc.createElement("span");
          iconSpan.className = "cgowm-mobile-pill-icon";
          inst.renderIconVisual(iconSpan, inst.config.icon);
          if (!iconSpan.hidden) pill.appendChild(iconSpan);
        }
        const labelSpan = doc.createElement("span");
        labelSpan.className = "cgowm-mobile-pill-label";
        labelSpan.textContent = inst.config.title || inst.config.shortTitle || inst.config.panelId;
        pill.appendChild(labelSpan);
        pill.addEventListener("click", (event) => {
          event.stopPropagation();
          this.handleMobilePillClick(inst.key);
        });
        pillNodes.push(pill);
      }
      dock.pillbar.replaceChildren(...pillNodes);
      if (actionInst) {
        const isActionActive = activeInst.key === actionInst.key;
        const actionIcon = actionInst.config.icon || "search";
        const actionLabel = actionInst.config.title || actionInst.config.shortTitle || "\u641C\u7D22";
        dock.actionKey = actionInst.key;
        dock.actionBtn.dataset.cgowmKey = actionInst.key;
        if (dock.actionBtn.dataset.iconName !== actionIcon) {
          renderCgoIcon(this, dock.actionBtn, actionIcon, 15);
        }
        dock.actionBtn.hidden = false;
        dock.actionBtn.classList.toggle("is-active", isActionActive);
        dock.actionBtn.setAttribute("aria-pressed", isActionActive ? "true" : "false");
        dock.actionBtn.title = actionLabel;
        dock.actionBtn.setAttribute("aria-label", actionLabel);
      } else {
        dock.actionKey = null;
        delete dock.actionBtn.dataset.cgowmKey;
        dock.actionBtn.hidden = true;
        dock.actionBtn.classList.remove("is-active");
        dock.actionBtn.setAttribute("aria-pressed", "false");
      }
      const activePill = dock.pillbar.querySelector('.cgowm-mobile-pill[aria-selected="true"]');
      if (activePill && prevHosted !== activeInst.key) {
        activePill.scrollIntoView?.({
          behavior: prevHosted ? "smooth" : "auto",
          block: "nearest",
          inline: "nearest",
          container: "nearest"
        });
      }
      if (!dock.connected) {
        dock.connected = true;
        dock.controller.connect();
      } else {
        dock.controller.recalculate();
        const targetDetent = dock.ducking ? "collapsed" : dock.state.mobileDetent;
        dock.controller.apply(targetDetent, false);
      }
    }
    handleViewportResize() {
      if (!this.initialized) return;
      const vp = viewportOf(this);
      this.lastViewportSize = { width: vp.width, height: vp.height };
      const wasUnified = Boolean(this.mobileDock && !this.mobileDock.element.hidden);
      const nowUnified = this.isUnifiedMobileActive();
      if (!nowUnified) {
        if (this.mobileDockSettleRaf) {
          this.windowRef.cancelAnimationFrame?.(this.mobileDockSettleRaf);
          this.mobileDockSettleRaf = null;
        }
        this.teardownMobileDock();
      }
      for (const instance of this.instances.values()) {
        instance.applyResponsiveMode();
        instance.keepInBounds();
      }
      this.syncSidebars();
      this.syncTabGroups();
      this.reflowStacks();
      if (nowUnified) {
        this.syncMobileDock();
        if (!wasUnified && typeof this.windowRef.requestAnimationFrame === "function") {
          if (this.mobileDockSettleRaf) {
            this.windowRef.cancelAnimationFrame?.(this.mobileDockSettleRaf);
          }
          this.mobileDockSettleRaf = this.windowRef.requestAnimationFrame(() => {
            this.mobileDockSettleRaf = null;
            if (!this.initialized || !this.isUnifiedMobileActive()) return;
            const dock = this.mobileDock;
            if (!dock || dock.element.hidden || dock.controller?.dragging) return;
            dock.controller?.recalculate?.();
            const targetDetent = dock.ducking ? "collapsed" : dock.state.mobileDetent;
            dock.controller?.apply?.(targetDetent, false);
          });
        }
      }
    }
    handleKeydown(event) {
      const active = this.resolve(this.activeKey);
      active?.trapFocus(event);
      if (event.key !== "Escape" || !active) return;
      if (["modal", "fullscreen"].includes(active.state.effectiveMode) && active.config.closeOnEscape !== false) {
        event.preventDefault();
        active.close();
      }
    }
    reportError(error, context = {}) {
      const detail = {
        hostId: this.host?.hostId || "uninitialized",
        key: context.key || null,
        phase: context.phase || "unknown",
        code: context.code || "cgowm_error",
        message: error instanceof Error ? error.message : String(error)
      };
      try {
        this.windowRef.dispatchEvent(new this.windowRef.CustomEvent("cgowm:error", { detail }));
      } catch {
      }
      this.host?.onError?.(error, detail);
    }
    dispose() {
      if (this.mobileDockSettleRaf) {
        this.windowRef.cancelAnimationFrame?.(this.mobileDockSettleRaf);
        this.mobileDockSettleRaf = null;
      }
      this.teardownMobileDock();
      this.mobileDock?.element?.remove();
      this.mobileDock = null;
      this.addons?.dispose?.();
      this.destroyAll();
      this.unbindViewportListeners();
      this.documentRef.removeEventListener("keydown", this.boundKeydown);
      this.documentRef?.documentElement?.removeAttribute?.("data-cgowm-mobile");
      this.sidebars.forEach(({ element }) => element.remove());
      this.sidebars.clear();
      this.hotZonePreview?.remove();
      this.sidebarDropIndicator?.remove();
      this.railTooltip?.remove();
      if (this.railFlashTimer) {
        this.windowRef.clearTimeout?.(this.railFlashTimer);
        this.railFlashTimer = null;
      }
      this.emitter.clear();
      this.initialized = false;
    }
  };

  // vendor/cgo-wm.c1a2b556/index.js
  var defaultManagers = /* @__PURE__ */ new WeakMap();
  function getDefaultManager(windowRef = globalThis.window) {
    if (!windowRef) throw new Error("\u5F53\u524D\u73AF\u5883\u6CA1\u6709 window\uFF0C\u65E0\u6CD5\u521B\u5EFA\u9ED8\u8BA4 CGoWM");
    if (!defaultManagers.has(windowRef)) defaultManagers.set(windowRef, new CgoWindowManager({ window: windowRef }));
    return defaultManagers.get(windowRef);
  }

  // vendor/cgo-wm.c1a2b556/global.js
  function installGlobalCgoWm(windowRef = globalThis.window) {
    if (!windowRef) return null;
    if (windowRef.CGoWM?.version === CGOWM_VERSION) return windowRef.CGoWM;
    const manager = getDefaultManager(windowRef);
    const requireApi = () => {
      if (!manager.initialized) throw new Error("\u8BF7\u5148\u8C03\u7528 CGoWM.init(hostConfig)");
      return manager.publicApi;
    };
    const facade = {
      version: CGOWM_VERSION,
      init: (hostConfig) => manager.init(hostConfig),
      configureHost: (patch) => manager.configureHost(patch),
      register: (...args) => requireApi().register(...args),
      update: (...args) => requireApi().update(...args),
      open: (...args) => requireApi().open(...args),
      close: (...args) => requireApi().close(...args),
      destroy: (...args) => requireApi().destroy(...args),
      minimize: (...args) => requireApi().minimize(...args),
      restore: (...args) => requireApi().restore(...args),
      isMinimized: (...args) => requireApi().isMinimized(...args),
      setMode: (...args) => requireApi().setMode(...args),
      get: (...args) => requireApi().get(...args),
      list: () => requireApi().list(),
      bringToFront: (...args) => requireApi().bringToFront(...args),
      setMobileDetent: (...args) => requireApi().setMobileDetent(...args),
      getMobileDetent: (...args) => requireApi().getMobileDetent(...args),
      setMobileDockDucking: (...args) => requireApi().setMobileDockDucking(...args),
      setActiveMobilePanel: (...args) => requireApi().setActiveMobilePanel(...args),
      getMobileWorkspaceState: () => requireApi().getMobileWorkspaceState(),
      on: (...args) => requireApi().on(...args),
      off: (...args) => requireApi().off(...args),
      alert: (...args) => requireApi().alert(...args),
      confirm: (...args) => requireApi().confirm(...args),
      prompt: (...args) => requireApi().prompt(...args),
      dialog: (...args) => requireApi().dialog(...args),
      openRemote: (...args) => requireApi().openRemote(...args),
      destroyAll: (...args) => requireApi().destroyAll(...args),
      getWorkArea: () => requireApi().getWorkArea(),
      getSidebarWidth: (...args) => requireApi().getSidebarWidth(...args),
      setSidebarWidth: (...args) => requireApi().setSidebarWidth(...args),
      groupWindows: (...args) => requireApi().groupWindows(...args),
      ungroupWindow: (...args) => requireApi().ungroupWindow(...args),
      setActiveTab: (...args) => requireApi().setActiveTab(...args),
      hasPersistedState: (...args) => requireApi().hasPersistedState(...args),
      isWorkspaceInitialized: () => requireApi().isWorkspaceInitialized(),
      markWorkspaceInitialized: () => requireApi().markWorkspaceInitialized(),
      resetWorkspace: (...args) => requireApi().resetWorkspace(...args),
      getWorkspaceSnapshot: () => requireApi().getWorkspaceSnapshot(),
      get addons() {
        return manager.addons;
      },
      registerAddon: (manifest) => manager.addons.registerAddon(manifest),
      registerAddons: (list) => manager.addons.registerAddons(list),
      registerBuiltinAddons: (options) => registerBuiltinAddons(manager, options),
      openAddonManager: (options) => requireApi().openAddonManager(options),
      registerCapability: (name, handler) => manager.addons.registerCapability(name, handler),
      invokeCapability: (name, payload) => manager.addons.invokeCapability(name, payload),
      resolveFlag: (componentId, options = {}) => resolveCgoWmFlag(componentId, { window: windowRef, ...options }),
      runWithFallback: (options) => runWithCgoWmFallback({ ...options, options: { window: windowRef, ...options?.options } }),
      __manager: manager
    };
    Object.freeze(facade);
    windowRef.CGoWM = facade;
    windowRef.dispatchEvent(new windowRef.CustomEvent("cgowm:loaded", { detail: { version: CGOWM_VERSION } }));
    return facade;
  }
  installGlobalCgoWm();
})();
