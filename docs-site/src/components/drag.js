// One finger, or the left mouse button, drags. A second finger is a pinch, and a right click is a menu.
export const startsDrag = (e) => e.isPrimary && e.button === 0 && !e.ctrlKey;
