import 'react-native-web'

declare module 'react-native-web' {
  interface PressableProps {
    accessibilityRole?: 'button'
  }
}
