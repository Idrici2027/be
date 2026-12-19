import { StyleSheet, View } from "react-native";

const BACKGROUND = "#121417";
const ACCENT = "#0A7EA4";

export default function HomeScreen() {
  return (
    <View style={styles.screen}>
      <View style={styles.mark} />
    </View>
  );
}

const styles = StyleSheet.create({
  screen: {
    flex: 1,
    alignItems: "center",
    justifyContent: "center",
    backgroundColor: BACKGROUND,
  },
  mark: {
    width: 28,
    height: 4,
    borderRadius: 2,
    backgroundColor: ACCENT,
    opacity: 0.72,
  },
});
