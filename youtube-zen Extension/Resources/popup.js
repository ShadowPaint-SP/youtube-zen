const storageKey = "shortsFilterEnabled";

const toggle = document.getElementById("shorts-filter-toggle");
const status = document.getElementById("toggle-status");

function setStatus(isEnabled) {
    status.textContent = isEnabled ? "Filters are active." : "Filters are off.";
}

async function readEnabledState() {
    const stored = await browser.storage.local.get(storageKey);
    return stored[storageKey] ?? true;
}

async function setEnabledState(isEnabled) {
    await browser.storage.local.set({
        [storageKey]: isEnabled
    });
}

browser.storage.onChanged.addListener((changes, areaName) => {
    if (areaName !== "local" || !(storageKey in changes)) {
        return;
    }

    const isEnabled = changes[storageKey].newValue ?? true;
    toggle.checked = isEnabled;
    setStatus(isEnabled);
});

toggle.addEventListener("change", async (event) => {
    const isEnabled = event.target.checked;
    setStatus(isEnabled);
    await setEnabledState(isEnabled);
});

const isEnabled = await readEnabledState();
toggle.checked = isEnabled;
setStatus(isEnabled);
