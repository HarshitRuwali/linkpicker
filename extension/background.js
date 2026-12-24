chrome.runtime.onInstalled.addListener(() =>
  chrome.contextMenus.create({
    id: "open-with",
    title: "Open Link With…",
    contexts: ["link"],
    targetUrlPatterns: ["http://*/*", "https://*/*"],
  })
);

// Handing the page an external scheme opens the LinkPicker app; the page itself stays put.
chrome.contextMenus.onClicked.addListener((info, tab) =>
  chrome.tabs.update(tab.id, { url: "linkpicker:" + info.linkUrl })
);
