const main = document.querySelector('main')
const [title, text, button] = main.children

window.app.onShow((message) => {
  title.textContent = message.title
  text.textContent = message.text
  button.textContent = message.button ?? ''
  button.hidden = !message.button
  const { width, height } = main.getBoundingClientRect()
  window.app.size(width, height)
})
button.addEventListener('click', () => window.app.press())
document.addEventListener('mouseenter', () => window.app.hover(true))
document.addEventListener('mouseleave', () => window.app.hover(false))
