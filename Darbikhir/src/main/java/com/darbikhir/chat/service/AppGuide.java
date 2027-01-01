package com.darbikhir.chat.service;

import com.darbikhir.security.AppRole;
import com.darbikhir.security.SecurityUtils;
import org.springframework.core.io.ClassPathResource;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.stream.Collectors;
import java.util.stream.Stream;

/** The features that really exist in the application, with their screens and the labels of their buttons. */
@Component
public class AppGuide {

    private static final String FILE = "chat/app-guide.json";
    private static final String BECOME_OWNER = "BECOME_OWNER";
    private static final String BECOME_SEMSAR = "BECOME_SEMSAR";

    private final List<Topic> topics;

    public AppGuide(ObjectMapper objectMapper) {
        try (InputStream file = new ClassPathResource(FILE).getInputStream()) {
            this.topics = objectMapper.readValue(file, new TypeReference<List<Topic>>() {
            });
        } catch (IOException ex) {
            throw new UncheckedIOException("Cannot read " + FILE, ex);
        }
    }

    /** Who can open the screen of a topic. */
    enum Access {
        PUBLISHER,
        SEMSAR
    }

    /**
     * @param about  what the topic is about, for the model
     * @param access null for every member
     * @param steps  in French, English and Arabic. The names between « » stay in French, as on the screens
     */
    record Topic(
            String topic, String about, String button, String route, Access access,
            Map<ReplyLanguage, List<String>> steps) {

        /** Darija has no usual written form: its steps are in the language read with the same letters. */
        List<String> stepsIn(ReplyLanguage language) {
            return steps.get(switch (language) {
                case FRENCH, DARIJA -> ReplyLanguage.FRENCH;
                case ENGLISH -> ReplyLanguage.ENGLISH;
                case ARABIC, DARIJA_ARABIC -> ReplyLanguage.ARABIC;
            });
        }
    }

    /** "PUBLISH_LISTING: publish or create a rental listing; ..." */
    String summary() {
        return topics.stream().map(topic -> topic.topic() + ": " + topic.about()).collect(Collectors.joining("; "));
    }

    List<String> names() {
        return topics.stream().map(Topic::topic).toList();
    }

    /** The steps for this member: whoever lacks the role first learns how to get it, and gets that button. */
    Optional<Topic> find(String name, Authentication member) {
        return byName(name).map(topic -> {
            if (topic.access() == null || canOpen(topic.access(), member)) {
                return topic;
            }
            Topic first = byName(topic.access() == Access.SEMSAR ? BECOME_SEMSAR : BECOME_OWNER).orElseThrow();
            return new Topic(topic.topic(), topic.about(), first.button(), first.route(), null,
                    topic.steps().entrySet().stream().collect(Collectors.toMap(Map.Entry::getKey, steps ->
                            Stream.concat(first.steps().get(steps.getKey()).stream(), steps.getValue().stream())
                                    .toList())));
        });
    }

    boolean canOpen(String name, Authentication member) {
        return byName(name).filter(topic -> topic.access() == null || canOpen(topic.access(), member)).isPresent();
    }

    private Optional<Topic> byName(String name) {
        String wanted = name.trim().toUpperCase(Locale.ROOT);
        return topics.stream().filter(topic -> topic.topic().equals(wanted)).findFirst();
    }

    private static boolean canOpen(Access access, Authentication member) {
        return SecurityUtils.hasRole(member, AppRole.SEMSAR)
                || (access == Access.PUBLISHER && SecurityUtils.hasRole(member, AppRole.OWNER));
    }
}
