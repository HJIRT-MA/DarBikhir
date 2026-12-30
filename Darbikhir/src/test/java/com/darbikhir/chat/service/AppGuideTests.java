package com.darbikhir.chat.service;

import org.junit.jupiter.api.Test;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;

import static org.assertj.core.api.Assertions.assertThat;

/** The assistant must only explain what exists, so its guide is compared with the source of the application. */
class AppGuideTests {

    private static final Path APPLICATION = Path.of("..", "DarBikhir-front", "lib");
    private static final Pattern BUTTON_NAME = Pattern.compile("« ([^»]+) »");

    private final AppGuide guide = new AppGuide(new ObjectMapper());

    @Test
    void everyRouteAndEveryButtonNameExistsInTheApplication() throws IOException {
        String source = applicationSource();
        for (String name : guide.names()) {
            AppGuide.Topic topic = guide.find(name, null).orElseThrow();
            assertThat(source).as(name).contains("'" + topic.route() + "'");
            for (String step : topic.steps()) {
                Matcher button = BUTTON_NAME.matcher(step);
                while (button.find()) {
                    assertThat(source).as(name + ": " + step).contains("'" + button.group(1));
                }
            }
        }
    }

    private static String applicationSource() throws IOException {
        try (Stream<Path> files = Files.walk(APPLICATION)) {
            List<Path> sources = files.filter(file -> file.toString().endsWith(".dart")).toList();
            StringBuilder text = new StringBuilder();
            for (Path file : sources) {
                text.append(Files.readString(file)).append('\n');
            }
            return text.toString();
        }
    }
}
